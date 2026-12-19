import Toybox.Application;
import Toybox.Lang;

module Settings {
    function read(key, fallback) {
        var value = Application.Properties.getValue(key);
        if (value == null) {
            return fallback;
        }
        return value;
    }

    function watchToken() {
        var token = read(SettingKeys.TOKEN, "");
        if (token.length() == 0) {
            token = BuildToken.WATCH_TOKEN;
        }
        if (token.length() == 0) {
            return null;
        }
        return token;
    }
}
