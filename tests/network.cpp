// Linux Qt integration test: export mock firmware symbols to dlsym.
#include "../src/network.h"
#include <QGuiApplication>
#include <QElapsedTimer>
#include <QFile>
#include <QDebug>
#include <cassert>

static std::atomic_int power, connects, pings, queries;
static std::atomic_bool up;
extern "C" int QueryNetwork() { ++queries; return up ? 0x0202 : 2; }
extern "C" int WiFiPower(int on) {
    assert(on == 1 && !up);
    ++power;
    return 0;
}
extern "C" int NetConnect(const char *name) {
    assert(!name && power == connects + 1);
    ++connects;
    QThread::msleep(100);
    up = true;
    return 0;
}
#ifndef WITHOUT_PING
extern "C" int NetMgrPing() { return ++pings; }
#endif

static void waitFor(auto condition, int limit = 3000) {
    QElapsedTimer clock;
    clock.start();
    while (!condition()) {
        assert(clock.elapsed() < limit);
        QCoreApplication::processEvents();
        QThread::msleep(5);
    }
}

int main(int argc, char **argv) {
    QGuiApplication app(argc, argv);
    const QUrl url("https://localhost/test");
    auto carrier = [](bool enabled) {
        QFile file(QStringLiteral(NETWORK_FS_ROOT "/sys/class/net/eth0/carrier"));
        assert(file.open(QIODevice::WriteOnly));
        file.write(enabled ? "1\n" : "0\n");
    };
    for (int scenario = 0; scenario < 3; ++scenario) {
        // Normal handoff, stale flags with a live route, then delayed flags.
        up = scenario == 0;
        carrier(scenario == 1);
        queries = 0;
        Network handoff;
        bool ready = false;
        QObject::connect(&handoff, &Network::connectingChanged, [] { assert(false); });
        QObject::connect(&handoff, &Network::checked, [&](int, QString error) {
            assert(error.isEmpty());
            ready = true;
        });
        handoff.prepareStartup(url);
        int id = handoff.acquire(url);
        if (scenario == 2) {
            waitFor([] { return queries > 0; });
            up = true;
        }
        waitFor([&] { return ready; });
        handoff.release(id);
        assert(power == 0 && connects == 0);
    }
    up = false;
    pings = 0;
    Network network;
    int transitions = 0;
    QObject::connect(&network, &Network::connectingChanged, [&] {
        ++transitions;
        assert(network.isConnecting() == (transitions % 2 == 1));
    });
    int ready = 0;
    QObject::connect(&network, &Network::checked, [&](int, QString error) {
        assert(error.isEmpty());
        ++ready;
    });
    network.prepareStartup(url);
    waitFor([] { return connects == 1; }); // no application GET submitted yet
    int first = network.acquire(url);
    int second = network.acquire(url);
    network.release(network.acquire(url));
    bool responsive = false;
    QTimer::singleShot(10, [&] { responsive = !up; });
    waitFor([&] { return ready == 2; });
    assert(responsive && connects == 1 && transitions == 2);
    network.release(first);
#ifndef WITHOUT_PING
    waitFor([] { return pings == 1; });
    up = false; // lose the access point during an interactive session
    waitFor([] { return pings == 2; }, 32000);
    assert(up && connects == 2);
#endif
    int attempts = connects;
    app.applicationStateChanged(Qt::ApplicationSuspended);
    up = false;
    app.applicationStateChanged(Qt::ApplicationActive);
    waitFor([&] { return connects == attempts + 1 && up; });
    assert(ready == 2); // no replay on resume
    network.release(second);
    up = false;
#ifndef WITHOUT_PING
    int before = pings;
    QEventLoop idle;
    QTimer::singleShot(31000, Qt::PreciseTimer, &idle, &QEventLoop::quit);
    idle.exec();
    assert(pings == before && connects == attempts + 1);
#endif
    network.acquire(url);
    waitFor([&] { return ready == 3; });
    assert(connects == attempts + 2);
    up = false;
    network.acquire(url);
    waitFor([&] { return connects == attempts + 3; });
    QTimer::singleShot(0, &app, &QCoreApplication::quit);
    app.exec();
    assert(ready == 3);
}
