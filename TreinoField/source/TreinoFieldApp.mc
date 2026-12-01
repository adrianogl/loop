import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

class TreinoFieldApp extends Application.AppBase {
    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() {
        return [new TreinoFieldView()];
    }
}
