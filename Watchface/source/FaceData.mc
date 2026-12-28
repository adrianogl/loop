import Toybox.Application;
import Toybox.Complications;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.Weather;

class FaceData {
    var temperature = null;
    var humidity = null;
    var dewPoint = null;
    var battery = null;
    var vo2max = null;
    var vo2Delta = null;
    var weeklyRunMeters = null;
    var weekPlannedKm = null;
    var weekDoneKm = null;
    var weekGoalKm = null;
    var readiness = null;
    var missingNight = false;
    var waiting = false;
    var trainingStatus = null;
    var nextWeek = null;
    var eventStart = null;
    var eventTitle = null;
    var nextRunDays = null;
    var nextRunTitle = null;
    var nextRaceName = null;
    var nextRaceDay = null;
    var nextRaceSeconds = null;
    var workout = null;
    var raceName = null;
    var raceDay = null;
    var raceSeconds = null;
    var middle = null;
    var footer = null;
    var showsNextWeek = true;
    var showsSeconds = true;
    var showsWeather = true;
    var badgeTitle = null;
    var badgeStreak = null;

    function initialize() {
    }

    function refresh() {
        readWeather();
        battery = System.getSystemStats().battery;
        vo2max = complicationValue(Complications.COMPLICATION_TYPE_VO2MAX_RUN);
        readBridge();
        weeklyRunMeters = weekDoneKm != null
            ? weekDoneKm.toFloat() * 1000
            : complicationValue(Complications.COMPLICATION_TYPE_WEEKLY_RUN_DISTANCE);
    }

    private function readWeather() {
        temperature = null;
        humidity = null;
        dewPoint = null;
        var conditions = Weather.getCurrentConditions();
        if (conditions != null) {
            temperature = conditions.temperature;
            humidity = conditions.relativeHumidity;
            dewPoint = DewPoint.fromConditions(conditions);
        }
    }

    private function readBridge() {
        readiness = null;
        missingNight = false;
        waiting = false;
        trainingStatus = null;
        nextWeek = null;
        vo2Delta = null;
        weekPlannedKm = null;
        weekDoneKm = null;
        var today = Format.isoDate(Gregorian.info(Time.now(), Time.FORMAT_SHORT));
        var day = Application.Storage.getValue(StorageKeys.READINESS_DAY);
        var isToday = day instanceof String && day.equals(today);
        if (isToday) {
            readiness = Application.Storage.getValue(StorageKeys.READINESS);
            var verdict = Application.Storage.getValue(StorageKeys.READINESS_VERDICT);
            missingNight = readiness == null && verdict instanceof String && verdict.equals(ReadinessBridge.MISSING_NIGHT);
            waiting = readiness == null && verdict instanceof String && verdict.equals(ReadinessBridge.WAITING);
        }
        var face = Application.Storage.getValue(StorageKeys.FACE);
        if (!(face instanceof Dictionary)) {
            face = {};
        }
        vo2Delta = number(face[ReadinessBridge.VO2_DELTA]);
        weekGoalKm = number(face[ReadinessBridge.WEEK_GOAL_KM]);
        var status = face[ReadinessBridge.TRAINING_STATUS];
        trainingStatus = status instanceof String ? status : null;
        var week = face[ReadinessBridge.NEXT_WEEK];
        nextWeek = week instanceof String ? week : null;
        if (isToday) {
            weekPlannedKm = number(face[ReadinessBridge.WEEK_PLANNED_KM]);
            weekDoneKm = number(face[ReadinessBridge.WEEK_DONE_KM]);
        }
        readNextEvent(face[ReadinessBridge.EVENTS]);
        readNextRun(face[ReadinessBridge.NEXT_RUNS]);
        readNextRace(face[ReadinessBridge.NEXT_RACE]);
        readTraining(face, isToday);
        readLayout(face[ReadinessBridge.LAYOUT]);
        readBadge(face[ReadinessBridge.BADGE], today);
    }

    private function readNextRun(runs) {
        nextRunDays = null;
        nextRunTitle = null;
        if (!(runs instanceof Array)) {
            return;
        }
        var todayInfo = Gregorian.info(Time.now(), Time.FORMAT_SHORT);
        for (var i = 0; i < runs.size(); i++) {
            var run = runs[i];
            if (!(run instanceof Dictionary)) {
                continue;
            }
            var day = civilDay(run[ReadinessBridge.NEXT_DAY]);
            var title = text(run[ReadinessBridge.NEXT_TITLE]);
            if (day == null || title == null) {
                continue;
            }
            var days = CivilDate.daysUntil(day, todayInfo);
            if (days >= 0) {
                nextRunDays = days;
                nextRunTitle = title;
                return;
            }
        }
    }

    private function readNextRace(race) {
        nextRaceName = null;
        nextRaceDay = null;
        nextRaceSeconds = null;
        if (!(race instanceof Dictionary)) {
            return;
        }
        nextRaceName = text(race[ReadinessBridge.NEXT_NAME]);
        nextRaceDay = civilDay(race[ReadinessBridge.NEXT_DAY]);
        nextRaceSeconds = number(race[ReadinessBridge.NEXT_PREDICTION]);
    }

    private function readBadge(badge, today) {
        badgeTitle = null;
        badgeStreak = null;
        if (!(badge instanceof Dictionary)) {
            return;
        }
        var day = badge[ReadinessBridge.BADGE_DAY];
        if (!(day instanceof String) || !day.equals(today)) {
            return;
        }
        badgeTitle = text(badge[ReadinessBridge.BADGE_TITLE]);
        var streak = number(badge[ReadinessBridge.BADGE_STREAK]);
        badgeStreak = streak != null && streak > 0 ? streak.toNumber() : null;
    }

    private function readTraining(face, isToday) {
        workout = isToday ? text(face[ReadinessBridge.WORKOUT]) : null;
        raceName = text(face[ReadinessBridge.RACE_NAME]);
        raceDay = civilDay(face[ReadinessBridge.RACE_DAY]);
        raceSeconds = number(face[ReadinessBridge.RACE_GOAL]);
        if (raceSeconds == null) {
            raceSeconds = number(face[ReadinessBridge.RACE_PREDICTION]);
        }
    }

    private function readLayout(layout) {
        middle = null;
        footer = null;
        showsNextWeek = true;
        showsSeconds = true;
        showsWeather = true;
        if (!(layout instanceof Dictionary)) {
            return;
        }
        middle = text(layout[ReadinessBridge.LAYOUT_MIDDLE]);
        footer = text(layout[ReadinessBridge.LAYOUT_FOOTER]);
        showsNextWeek = flag(layout[ReadinessBridge.LAYOUT_NEXT_WEEK]);
        showsSeconds = flag(layout[ReadinessBridge.LAYOUT_SECONDS]);
        showsWeather = flag(layout[ReadinessBridge.LAYOUT_WEATHER]);
    }

    private function civilDay(value) {
        if (!(value instanceof String) || value.length() != 10) {
            return null;
        }
        var year = value.substring(0, 4).toNumber();
        var month = value.substring(5, 7).toNumber();
        var day = value.substring(8, 10).toNumber();
        if (year == null || month == null || day == null) {
            return null;
        }
        return { :year => year, :month => month, :day => day };
    }

    private function text(value) {
        if (value instanceof String && value.length() > 0) {
            return value;
        }
        return null;
    }

    private function flag(value) {
        return !(value instanceof Boolean) || value;
    }

    private function readNextEvent(events) {
        eventStart = null;
        eventTitle = null;
        if (!(events instanceof Array)) {
            return;
        }
        var now = Time.now().value();
        for (var i = 0; i < events.size(); i++) {
            var event = events[i];
            if (!(event instanceof Dictionary)) {
                continue;
            }
            var start = number(event[ReadinessBridge.EVENT_START]);
            var title = event[ReadinessBridge.EVENT_TITLE];
            if (start != null && start > now && title instanceof String && title.length() > 0) {
                eventStart = start.toNumber();
                eventTitle = title;
                return;
            }
        }
    }

    private function number(value) {
        if (value instanceof Number || value instanceof Float || value instanceof Double || value instanceof Long) {
            return value;
        }
        return null;
    }

    private function complicationValue(type) {
        try {
            return Complications.getComplication(new Complications.Id(type)).value;
        } catch (e) {
            return null;
        }
    }
}
