import Toybox.Communications;
import Toybox.Lang;

class RunLoader {
    var callback;
    var tries = 0;
    var lastTry = null;
    var busy = false;
    var finished = false;

    function initialize(aCallback) {
        callback = aCallback;
    }

    function tick(nowMs) {
        if (finished || busy || tries >= Net.MAX_TRIES) {
            return;
        }
        if (lastTry != null && nowMs - lastTry < Net.RETRY_MS) {
            return;
        }
        var token = Settings.watchToken();
        if (token == null) {
            finished = true;
            return;
        }
        tries += 1;
        lastTry = nowMs;
        busy = true;
        try {
            Communications.makeWebRequest(
                Net.URL,
                null,
                {
                    :method => Communications.HTTP_REQUEST_METHOD_GET,
                    :headers => { "Authorization" => "Bearer " + token },
                    :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON
                },
                method(:onResponse)
            );
        } catch (e) {
            busy = false;
        }
    }

    function onResponse(code as Number, data as Dictionary or String or Null) as Void {
        busy = false;
        if (code == Net.OK) {
            finished = true;
            callback.invoke(data instanceof Dictionary ? data[RunKeys.RUN] : null);
            return;
        }
        if (code == Net.UNAUTHORIZED || code == Net.NOT_FOUND) {
            finished = true;
        }
    }
}
