#pragma once

#include <QHash>
#include <QThread>
#include <QTimer>
#include <QUrl>
#include <atomic>
#include <memory>

// A lease spans one transfer or one interactive WebEngine session.
class Network : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool connecting READ isConnecting NOTIFY connectingChanged)
public:
    bool isConnecting() const { return connecting; }
    Network();
    ~Network() override;
    void prepareStartup(const QUrl &url);
    Q_INVOKABLE int acquire(const QUrl &url);
    Q_INVOKABLE void release(int id);

signals:
    void connectingChanged();
    void checked(int id, QString error);

private:
    using Token = std::shared_ptr<std::atomic_bool>;
    struct Lease {
        QByteArray host;
        Token check;
        bool ready = false;
    };
    QString prepare(const QByteArray &host, const Token &token, bool pulse);
    void check(int id);
    void setActive(bool active);
    void heartbeat();
    QHash<int, Lease> leases;
    int serial = 0;
    int startup = 0;
    bool active = true;
    bool connecting = false;
    QTimer timer;
    Token ping;
    QThread thread;
    QObject *worker = new QObject;
};
