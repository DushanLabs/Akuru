#include "Library.h"
#include <QApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QTimer>
#include <QWindow>
int main(int argc, char **argv) {
  // Lomiri reports physical pixels per grid unit. Our Qt Quick Controls
  // layout uses nine logical pixels per unit. Honor explicit Qt overrides.
  const int grid = qEnvironmentVariableIntValue("GRID_UNIT_PX");
  if (qEnvironmentVariableIsSet("APP_ID") && grid > 9 &&
      !qEnvironmentVariableIsSet("QT_SCALE_FACTOR"))
    qputenv("QT_SCALE_FACTOR", QByteArray::number(grid / 9.0));
  QApplication app(argc, argv);
  app.setApplicationName("akuru.dushandev");
  app.setOrganizationName("akuru.dushandev");
  QString base = QCoreApplication::applicationDirPath() + "/..";
  Library lib(
      QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) +
          "/akuru.dushandev",
      base);
  QQmlApplicationEngine engine;
  engine.rootContext()->setContextProperty("library", &lib);
  engine.rootContext()->setContextProperty("touch",
                                           qEnvironmentVariableIsSet("APP_ID"));
  engine.load(QUrl::fromLocalFile(base + "/qml/Main.qml"));
  if (engine.rootObjects().isEmpty())
    return 1;
  if (grid > 0) {
    auto *window = qobject_cast<QWindow *>(engine.rootObjects().first());
    if (window)
      QTimer::singleShot(900, window, [window] {
        qInfo() << "Akuru viewport" << window->size() << "scale"
                << window->devicePixelRatio();
      });
  }
  return app.exec();
}
