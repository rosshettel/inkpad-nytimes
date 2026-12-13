#include "network.h"
#include <QGuiApplication>
#include <QElapsedTimer>
#include <QFile>
#include <QDebug>
#include <cstdio>
#include <cstdlib>
#include <dlfcn.h>
#include <netdb.h>
#include <inkview.h>

namespace {
// Optional at load time, including on SDKs predating NetMgrPing.
template<class T> T symbol(const char *name) {
    auto fn = reinterpret_cast<T>(dlsym(RTLD_DEFAULT, name));
    if (!fn) qWarning() << "Wi-Fi: missing" << name;
    return fn;
}

#ifndef NETWORK_FS_ROOT
#define NETWORK_FS_ROOT ""
#endif

bool routed(bool requireWifi = false) {
    QFile routes(QStringLiteral(NETWORK_FS_ROOT "/proc/net/route"));
    if (!routes.open(QIODevice::ReadOnly)) return false;
    while (true) {
        auto line = routes.readLine();
        if (line.isEmpty()) return false; // procfs reports a size of zero
        auto fields = line.simplified().split(' ');
        if (fields.size() < 8 || fields[1] != "00000000" || fields[7] != "00000000"
            || (fields[3].toUInt(nullptr, 16) & 0x201) != 1) continue; // UP, not REJECT
        if (!requireWifi) return true;
        // PB743K3's netagent runs wpa_supplicant on eth0. A stale route
        // alone (or a USB networking route) must not suppress a reconnect.
        const auto &iface = fields[0];
        if (iface != "eth0" && !iface.startsWith("wlan")) continue;
        QFile carrier(QStringLiteral(NETWORK_FS_ROOT "/sys/class/net/")
                      + QString::fromLatin1(iface) + QStringLiteral("/carrier"));
        if (carrier.open(QIODevice::ReadOnly) && carrier.readLine().trimmed() == "1") return true;
    }
}

// Only accessed on the serial worker, never on the Qt Quick thread.
struct InkView {
    decltype(&QueryNetwork) query = symbol<decltype(query)>("QueryNetwork");
    decltype(&WiFiPower) power = symbol<decltype(power)>("WiFiPower");
    decltype(&NetConnect) connect = symbol<decltype(connect)>("NetConnect");
    int (*ping)() = symbol<int(*)()>("NetMgrPing");
    bool connected = false;

    bool link() {
        int status = query();
        bool up = status >= 0 && (status & NET_CONNECTED);
        if (!up && routed(true)) {
            if (!connected)
                std::fprintf(stderr, "Wi-Fi: reusing active wireless route (InkView %d)\n", status);
            up = true;
        }
        if (up) connected = true;
        return up;
    }

    QString prepare(const QByteArray &host, const std::atomic_bool &cancelled, bool pulse,
                    auto setConnecting) {
        if (!query) return QStringLiteral("Wi-Fi status unavailable on this firmware.");
        // InkView can briefly report no connection during task handoff.
        bool reconnect = !link();
        for (int i = 0; reconnect && i < 3 && !cancelled; ++i) {
            QThread::msleep(150);
            reconnect = !link();
        }
        if (cancelled) return {};
        if (reconnect) {
            if (connected) std::fprintf(stderr, "Wi-Fi: disconnected\n");
            connected = false;
            if (!power || !connect) return QStringLiteral("Enable Wi-Fi in Settings and retry.");
            setConnecting(true);
            std::fprintf(stderr, "Wi-Fi: connecting\n");
            int powerStatus = power(1);
            qInfo() << "Wi-Fi: WiFiPower(1)" << powerStatus;
            int result = cancelled ? NET_ABORTED : connect(nullptr);
            setConnecting(false);
            std::fprintf(stderr, "Wi-Fi: NetConnect returned %d\n", result);
            if (result != NET_OK) return QStringLiteral("Couldn’t connect to Wi-Fi.");
        }
        if (pulse && !reconnect && routed()) return {};
        // DHCP and resolv.conf can lag behind NET_OK. Refresh glibc's
        // per-thread resolver after the route appears (as in KOReader).
        bool route = false;
        QElapsedTimer elapsed;
        elapsed.start();
        while (!cancelled && elapsed.elapsed() < 10000) {
            route = link() && routed();
            if (route) {
                static auto reset = [] {
                    auto fn = dlsym(RTLD_DEFAULT, "res_init");
                    return reinterpret_cast<int(*)()>(fn ? fn : dlsym(RTLD_DEFAULT, "__res_init"));
                }();
                if (reset) reset();
                addrinfo hints{}, *addresses = nullptr;
                hints.ai_family = AF_INET;
                hints.ai_socktype = SOCK_STREAM;
                int rc = getaddrinfo(host.constData(), nullptr, &hints, &addresses);
                if (!rc) {
                    freeaddrinfo(addresses);
                    if (cancelled) return {};
                    if (link() && routed()) {
                        if (reconnect) qInfo() << "Wi-Fi: reconnected, route and DNS ready";
                        return {};
                    }
                } else qWarning() << "Wi-Fi: DNS failure" << host << gai_strerror(rc);
            }
            QThread::msleep(route ? 1000 : 250);
        }
        return route ? QStringLiteral("DNS lookup failed. Check Wi-Fi.")
                     : QStringLiteral("No Wi-Fi route. Check the connection.");
    }
};

InkView &api() {
    static InkView instance;
    return instance;
}
}

Network::Network() {
    worker->moveToThread(&thread);
    connect(&thread, &QThread::finished, worker, &QObject::deleteLater);
    thread.start();
    timer.setInterval(30000);
    timer.setTimerType(Qt::PreciseTimer);
    connect(&timer, &QTimer::timeout, this, &Network::heartbeat);
    connect(qGuiApp, &QGuiApplication::applicationStateChanged, this,
            [this](Qt::ApplicationState state) { setActive(state == Qt::ApplicationActive); });
    connect(qGuiApp, &QCoreApplication::aboutToQuit, this, [this] { setActive(false); });
}

Network::~Network() {
    setActive(false);
    thread.quit();
    // A firmware dialog or libc resolver may still be blocked. Never kill
    // that thread inside InkView or tear down Qt underneath it.
    if (!thread.wait(1500)) {
        qWarning() << "Wi-Fi: exiting with native operation pending";
        std::_Exit(0);
    }
}

void Network::prepareStartup(const QUrl &url) {
    qInfo() << "Wi-Fi: requesting connectivity at startup";
    startup = acquire(url);
}

int Network::acquire(const QUrl &url) {
    // Hand the pending check to the feed, even if a cached cover requests
    // a different host first. Never reuse a completed readiness result.
    if (startup && leases[startup].host == url.host().toLatin1()) {
        int id = startup;
        startup = 0;
        return id;
    }
    int id = ++serial;
    leases.insert(id, {url.host().toLatin1(), {}, false});
    if (active) check(id);
    return id;
}

void Network::release(int id) {
    if (id == startup) startup = 0;
    auto lease = leases.take(id);
    if (lease.check) *lease.check = true;
    if (leases.isEmpty()) {
        timer.stop();
        if (ping) *ping = true;
    }
}

void Network::setActive(bool value) {
    if (active == value) return;
    active = value;
    if (!active) {
        timer.stop();
        if (ping) *ping = true;
        for (auto &lease : leases)
            if (lease.check) *lease.check = true;
    } else {
        qInfo() << "Wi-Fi: resumed, rechecking" << leases.size() << "leases";
        for (int id : leases.keys()) check(id);
    }
}

QString Network::prepare(const QByteArray &host, const Token &token, bool pulse) {
    return api().prepare(host, *token, pulse, [this, token](bool value) {
        QMetaObject::invokeMethod(this, [this, token, value] {
            if ((value && *token) || connecting == value) return;
            connecting = value;
            emit connectingChanged();
        });
    });
}

void Network::check(int id) {
    auto &lease = leases[id];
    auto token = lease.check = std::make_shared<std::atomic_bool>(false);
    QMetaObject::invokeMethod(worker, [this, id, token, host = lease.host] {
        if (*token) return;
        auto error = prepare(host, token, false);
        QMetaObject::invokeMethod(this, [this, id, token, error] {
            if (*token) return;
            if (id == startup) {
                // No consumer yet: don't keep Wi-Fi awake on our own.
                release(id);
                return;
            }
            if (!error.isEmpty()) {
                qWarning() << "Wi-Fi:" << error;
                emit checked(id, error);
                return;
            }
            if (!timer.isActive()) {
                timer.start();
                heartbeat();
            }
            // Resume checks must not replay a browser form or a running GET.
            if (!leases[id].ready) {
                leases[id].ready = true;
                emit checked(id, {});
            }
        });
    });
}

void Network::heartbeat() {
    if (!active || leases.isEmpty() || (ping && !*ping)) return;
    auto token = ping = std::make_shared<std::atomic_bool>(false);
    QMetaObject::invokeMethod(worker, [this, token, host = leases.cbegin()->host] {
        if (*token) return;
        auto error = prepare(host, token, true);
        if (error.isEmpty() && api().ping && !*token) {
            int status = api().ping();
            qInfo() << "Wi-Fi: NetMgrPing" << status;
        }
        QMetaObject::invokeMethod(this, [this, token, error] {
            if (token->exchange(true) || error.isEmpty()) return;
            qWarning() << "Wi-Fi: reconnect failed:" << error;
            for (int id : leases.keys())
                if (leases.value(id).ready) emit checked(id, error);
        });
    });
}
