import Toybox.Graphics;
import Toybox.Lang;

module Theme {
    const BG = 0x000000;
    const TXT = 0xE8ECEF;
    const TXT_SOFT = 0xC9CDD1;
    const DIM = 0x8A949F;
    const LINE = 0x262E38;
    const LIME = 0xC8F05A;
    const LIME_LANE = 0x50601F;
    const RUNNER = 0xEDEFF2;
    const BLUE = 0x5C9DF0;
    const YELLOW = 0xFFC24C;
    const RED_LIGHT = 0xFF8080;
    const RED = 0xF05C72;
    const AOD_TIME = 0x8A949F;
    const AOD_DIM = 0x5C6168;
    const AOD_LOGO = 0x5E7A2A;
    const REST = 0xF05C72;
    const MODERATE = 0xFFC24C;
    const HARD = 0xC8F05A;
    const REST_TRACK = 0x501A22;
    const MODERATE_TRACK = 0x59441A;
    const HARD_TRACK = 0x2F3A16;
    const PLAN = 0x5C9DF0;
}

module TrainingStatusStyle {
    function of(key) {
        if (key == null) { return null; }
        if (key.equals("PRODUCTIVE")) { return ["PRODUTIVO", 0x4CC35A, :arrow, -45]; }
        if (key.equals("MAINTAINING")) { return ["MANUTENÇÃO", 0xFFC24C, :arrow, 0]; }
        if (key.equals("PEAKING")) { return ["PICO", 0xB57CFF, :peak, 0]; }
        if (key.equals("RECOVERY")) { return ["RECUPERAÇÃO", 0x5C9DF0, :ring, 0]; }
        if (key.equals("UNPRODUCTIVE")) { return ["IMPRODUTIVO", 0xFF9A3C, :arrow, 45]; }
        if (key.equals("DETRAINING")) { return ["DESTREINANDO", 0x8A949F, :arrow, 90]; }
        if (key.equals("OVERREACHING")) { return ["EXCESSO", 0xF05C72, :alert, 0]; }
        if (key.equals("STRAINED")) { return ["ESFORÇADO", 0xF05C72, :alert, 0]; }
        return null;
    }
}

module Texts {
    const WEEKDAYS = ["DOM", "SEG", "TER", "QUA", "QUI", "SEX", "SÁB"];
    const MONTHS = ["JAN", "FEV", "MAR", "ABR", "MAI", "JUN", "JUL", "AGO", "SET", "OUT", "NOV", "DEZ"];
    const VO2 = "VO2 MÁX.";
    const THREE_MONTHS = "3M";
    const VERDICT_REST = "DESCANSO";
    const VERDICT_MODERATE = "MODERADO";
    const VERDICT_HARD = "FORTE";
    const WEEK_KM = "KM SEMANA";
    const READINESS = "PRONTIDÃO";
    const NO_VALUE = "--";
    const NO_NIGHT = "SEM DADOS";
    const WAITING = "AGUARDANDO";
    const NEXT_WEEK = "PRÓXIMA SEMANA";
    const TODAY = "HOJE";
    const TOMORROW = "AMANHÃ";
    const IN = "EM";
    const MINUTES = "MIN";
    const HOURS = "H";
    const SEPARATOR = " · ";
    const ELLIPSIS = "…";
    const RACE = "PROVA";
    const WORKOUT = "TREINO";
    const DAYS = "d";
    const SPACE = " ";
    const NEW_BADGE = "SELO NOVO";
    const WEEK_IN_PLAN = "SEMANA NO PLANO";
    const WEEKS_IN_PLAN = "SEMANAS NO PLANO";
    const WEEK = "SEMANA";
    const WEEKS = "SEMANAS";
}

module FaceLayout {
    const MIDDLE_RACE = "race";
    const MIDDLE_WORKOUT = "workout";
    const FOOTER_WORKOUT = "workout";
    const FOOTER_RACE = "race";
}

(:background)
module StorageKeys {
    const READINESS = "readiness";
    const READINESS_DAY = "readinessDay";
    const READINESS_VERDICT = "readinessVerdict";
    const FACE = "face";
}

(:background)
module ReadinessBridge {
    const URL = "https://loop.aglv.dev/api/v1/watch/readiness";
    const INTERVAL_SECONDS = 15 * 60;
    const DAY = "day";
    const SCORE = "score";
    const VERDICT = "verdict";
    const MISSING_NIGHT = "Noite sem dados";
    const WAITING = "Aguardando";
    const VO2_DELTA = "vo2Delta";
    const WEEK_PLANNED_KM = "weekPlannedKm";
    const WEEK_DONE_KM = "weekDoneKm";
    const WEEK_GOAL_KM = "weekGoalKm";
    const TRAINING_STATUS = "trainingStatus";
    const NEXT_WEEK = "nextWeek";
    const EVENTS = "events";
    const EVENT_START = "start";
    const EVENT_TITLE = "title";
    const NEXT_RUNS = "nextRuns";
    const NEXT_RACE = "nextRace";
    const NEXT_DAY = "day";
    const NEXT_TITLE = "title";
    const NEXT_NAME = "name";
    const NEXT_PREDICTION = "prediction";
    const WORKOUT = "workout";
    const RACE_NAME = "raceName";
    const RACE_DAY = "raceDay";
    const RACE_GOAL = "raceGoal";
    const RACE_PREDICTION = "racePrediction";
    const LAYOUT = "layout";
    const LAYOUT_MIDDLE = "middle";
    const LAYOUT_FOOTER = "footer";
    const LAYOUT_NEXT_WEEK = "nextWeek";
    const LAYOUT_SECONDS = "seconds";
    const LAYOUT_WEATHER = "weather";
    const BADGE = "badge";
    const BADGE_TITLE = "title";
    const BADGE_DAY = "day";
    const BADGE_STREAK = "streak";
    const UNAUTHORIZED = 401;
    const NOT_FOUND = 404;
}

module DewPointBands {
    const UPPER_LIMITS_CELSIUS = [15.5, 18.5, 21.5];
    const COLORS = [Theme.BLUE, Theme.YELLOW, Theme.RED_LIGHT];
    const ABOVE_LAST = Theme.RED;
    const MAGNUS_B = 17.62;
    const MAGNUS_C = 243.12;
}

module ReadinessBands {
    const MODERATE_FROM = 40;
    const HARD_FROM = 70;
}

module ClockDigits {
    const BASELINE = 89;
}

module Defaults {
    const KM_SCALE_MARGIN = 1.1;
}

module FontSpecs {
    const BOLD = "RobotoCondensedBold";
    const REGULAR = "RobotoCondensedRegular";
    const ALL = {
        :date => [BOLD, 23, Graphics.FONT_XTINY],
        :temperature => [BOLD, 37, Graphics.FONT_SMALL],
        :humidity => [REGULAR, 29, Graphics.FONT_XTINY],
        :battery => [BOLD, 29, Graphics.FONT_XTINY],
        :statValue => [BOLD, 42, Graphics.FONT_SMALL],
        :statGoal => [REGULAR, 24, Graphics.FONT_XTINY],
        :label => [BOLD, 17, Graphics.FONT_XTINY],
        :delta => [BOLD, 17, Graphics.FONT_XTINY],
        :eventLabel => [BOLD, 19, Graphics.FONT_XTINY],
        :eventTitle => [BOLD, 26, Graphics.FONT_TINY],
        :eventTitleSmall => [BOLD, 22, Graphics.FONT_XTINY],
        :aodDate => [BOLD, 22, Graphics.FONT_XTINY],
        :aodEventTitle => [BOLD, 22, Graphics.FONT_XTINY]
    };
}

module Layout {
    const REFERENCE_SIZE = 454.0;
    const AOD_SHIFTS = [[0, 0], [18, 10], [0, 20], [-18, 10]];
    const LOGO_TOP = 35;
    const LOGO_WIDTH = 26;
    const LOGO_HEIGHT = 18;
    const LOGO_GAP = 9;
    const DATE_BASELINE = 51;
    const WEATHER_BASELINE = 101;
    const CLOCK_BASELINE = 221;
    const SECONDS_GAP = 7;
    const LEFT_COLUMN = 112;
    const RIGHT_COLUMN = 343;
    const LEFT_DIVIDER = 171;
    const RIGHT_DIVIDER = 285;
    const DIVIDER_TOP = 261;
    const DIVIDER_BOTTOM = 341;
    const STAT_BASELINE = 288;
    const LABEL_BASELINE = 316;
    const DELTA_BASELINE = 338;
    const BAR_TOP = 328;
    const BAR_HEIGHT = 6;
    const READINESS_BAR_LEFT = 77;
    const READINESS_BAR_WIDTH = 73.0;
    const KM_BAR_LEFT = 304;
    const KM_BAR_WIDTH = 77;
    const EVENT_LABEL_BASELINE = 389;
    const EVENT_TITLE_BASELINE = 418;
    const EVENT_TITLE_MAX = 233;
    const MIDDLE_COLUMN = 227;
    const MIDDLE_TEXT_MAX = 104;
    const FOOTER_GAP = 8;
    const AOD_LOGO_TOP = 58;
    const AOD_LOGO_WIDTH = 22;
    const AOD_LOGO_HEIGHT = 15;
    const AOD_DATE_BASELINE = 72;
    const AOD_CLOCK_BASELINE = 222;
    const AOD_EVENT_LABEL_BASELINE = 388;
    const AOD_EVENT_TITLE_BASELINE = 413;
    const AOD_EVENT_TITLE_MAX = 190;
}
