import Toybox.Graphics;

module Palette {
    const BG = Graphics.COLOR_BLACK;
    const TXT = 0xE8ECEF;
    const SOFT = 0xC9CDD1;
    const DIM = 0x8A949F;
    const GRAY = 0x5C6168;
    const FAINT = 0x3A4048;
    const LINE = 0x262E38;
    const LILAC = 0xB59CFF;
    const LILAC_DIM = 0x4B4470;
    const RING_OFF = 0x22262D;
    const LIME = 0xC8F05A;
    const LIME_BG = 0x1A2210;
    const LIME_DIM = 0x3D4A1A;
    const REST = 0x7FB2FF;
    const REST_DIM = 0x1C2A3D;
    const YELLOW = 0xFFC24C;
    const HR = 0xE5534B;
}

module RunKeys {
    const RUN = "run";
    const VERSION = "v";
    const DAY = "day";
    const TOTAL = "total";
    const STEPS = "steps";
    const RING = "ring";
    const HEAT = "heat";
    const LABEL = "label";
}

module StepPos {
    const KIND = 0;
    const METERS = 1;
    const SECONDS = 2;
    const SLOW = 3;
    const FAST = 4;
    const RING = 5;
    const TERRAIN = 6;
    const REP = 7;
    const REPS = 8;
    const HEAT = 9;
    const ZONE = 10;
    const SIZE_V1 = 10;
    const SIZE = 11;
}

module StepKind {
    const WARMUP = 0;
    const STEADY = 1;
    const WORK = 2;
    const REST = 3;
    const COOLDOWN = 4;
    const STRIDE = 5;
    const MAX = 5;
}

module RingKind {
    const STEADY = 0;
    const WORK = 1;
    const JOG = 2;
    const MAX = 2;
}

module Terrain {
    const NONE = 0;
    const UP = 1;
    const FLAT = 2;
    const DOWN = 3;
    const MAX = 3;
}

module RunLimits {
    const VERSION = 1;
    const MAX_STEPS = 80;
    const MAX_RING = 40;
    const MAX_HEAT = 12;
    const MAX_METERS = 50000;
    const MAX_SECONDS = 7200;
    const MIN_PACE = 120;
    const MAX_PACE = 900;
    const MAX_DELTA = 60;
    const MAX_TOTAL = 200000;
    const MAX_LABEL = 14;
    const MAX_ZONE = 5;
    const EASY_ZONE = 2;
}

module Intensity {
    const ACTIVE = 0;
    const REST = 1;
    const WARMUP = 2;
    const COOLDOWN = 3;
    const RECOVERY = 4;
    const INTERVAL = 5;
}

module NativeStep {
    const INTENSITY = 0;
    const DURATION_TYPE = 1;
    const DURATION_VALUE = 2;
    const LOW = 3;
    const HIGH = 4;
    const REP = 5;
    const TIME = 0;
    const DISTANCE = 1;
    const TARGET_SPEED = 0;
}

module Mode {
    const STEADY = 0;
    const WORK = 1;
    const REST = 2;
}

module Screen {
    const WAITING = 0;
    const FREE = 1;
    const NO_PLAN = 2;
    const PLAN = 3;
    const DONE = 4;
}

module BandState {
    const OK = 0;
    const FAST = 1;
    const SLOW = 2;
    const WAIT = 3;
}

module SegmentState {
    const FUTURE = 0;
    const CURRENT = 1;
    const DONE_OK = 2;
    const DONE_OFF = 3;
    const NEXT_REST = 4;
}

module PaceRules {
    const WINDOW_MS = 30000;
    const BUFFER = 40;
    const WORK_TOLERANCE_S = 3;
    const MIN_WORK_METERS = 30;
    const MIN_WINDOW_METERS = 10;
    const MAX_SHOWN = 1800;
    const FALLBACK = 360;
}

module DurationCheck {
    const METERS = 5;
    const SECONDS = 2;
    const CENTI = 100;
    const MILLI = 1000;
}

module DriftRules {
    const MIN_ETAPA_S = 900;
    const EASY_LIMIT = 5;
    const HARD_LIMIT = 8;
    const EASY_WIDTH_S = 12;
    const MIN_BASE_S = 60;
    const MIN_CURRENT_S = 120;
    const FREE_EXPECTED_S = 1800;
    const MIN_SPEED = 1.0;
    const NO_PLAN_MIN_METERS = 3000;
}

module DriftKeys {
    const FREE = -10;
    const NATIVE = 1000;
}

module Net {
    const URL = "https://training.aglv.dev/api/v1/watch/readiness?run=1";
    const OK = 200;
    const UNAUTHORIZED = 401;
    const NOT_FOUND = 404;
    const RETRY_MS = 60000;
    const MAX_TRIES = 5;
}

module Gps {
    const USABLE = 3;
}

module StorageKeys {
    const RUN = "run";
}

module SettingKeys {
    const TOKEN = "watchToken";
}

module Layout {
    const FULL_MIN_H = 400;
    const HALF_MIN_W = 440;
    const HALF_MIN_H = 200;
    const TITLE_Y = 0.167;
    const VALUE_Y = 0.269;
    const BIG_Y = 0.467;
    const RANGE_Y = 0.595;
    const CAPTION_Y = 0.62;
    const BOTTOM_LABEL_Y = 0.802;
    const BOTTOM_VALUE_Y = 0.877;
    const BOTTOM_SINGLE_Y = 0.837;
    const HR_Y = 0.643;
    const REST_NEXT_Y = 0.762;
    const REST_LAST_Y = 0.863;
    const DONE_CAPTION_Y = 0.628;
    const DONE_LINE_Y = 0.749;
    const DONE_DRIFT_Y = 0.855;
    const HALF_LABEL_Y = 0.273;
    const HALF_BIG_Y = 0.537;
    const HALF_RANGE_Y = 0.731;
    const BOTTOM_HALF_LABEL_Y = 0.14;
    const BOTTOM_HALF_BIG_Y = 0.40;
    const BOTTOM_HALF_RANGE_Y = 0.58;
    const COMPACT_BIG_Y = 0.42;
    const COMPACT_WORD_Y = 0.82;
    const BIG_MAX_W = 400;
    const RANGE_W = 320;
    const HALF_RANGE_W = 260;
    const EDGE_PAD = 24;
    const RANGE_H = 20;
    const TRACK_TOP = 6;
    const TRACK_H = 8;
    const BAND_TOP = 4;
    const BAND_H = 12;
    const BAND_FROM = 0.15;
    const BAND_SPAN = 0.70;
    const DOT = 22;
    const DOT_BORDER = 4;
    const RANGE_LABEL_DY = 52;
    const HALF_RANGE_LABEL_DY = 36;
}

module Words {
    const SEP = " · ";
    const KM = " KM";
    const M = " M";
    const S = " S";
    const SLASH = " / ";
    const DASH = "–";
    const MINUS = "−";
    const PLUS = "+";
    const COMMA = ",";
    const PERCENT = "%";
    const NO_PACE = "-:--";
    const WARMUP = "AQUECIMENTO";
    const WORKOUT = "TREINO";
    const BLOCK = "BLOCO";
    const WORK = "TIRO";
    const REST = "DESCANSO";
    const JOG = "TROTE";
    const COOLDOWN = "DESAQUECIMENTO";
    const STRIDE = "STRIDE";
    const RUN = "CORRIDA";
    const UP = "SUBIDA";
    const FLAT = "PLANO";
    const DOWN = "DESCIDA";
    const LEFT = "FALTAM ";
    const NEXT = "PRÓXIMO ";
    const IN = " EM ";
    const AFTER = "DEPOIS: ";
    const AFTER_LABEL = "DEPOIS";
    const LAST = "ÚLTIMO ";
    const LAST_LABEL = "ÚLTIMO";
    const FREE = "CORRIDA LIVRE";
    const NO_APP_WORKOUT = "SEM TREINO DO APP";
    const NO_PLAN = "SEM PLANO DO APP";
    const WAIT_GPS = "AGUARDANDO GPS";
    const GPS_READY = "GPS PRONTO";
    const DONE = "FIM";
    const PACE = "PACE";
    const AVERAGE_PACE = "PACE MÉDIO";
    const IN_BAND = "FAIXA";
    const OK = "NA FAIXA";
    const HOLD = "SEGURA";
    const LOOSEN = "SOLTA";
    const DRIFT = "DERIVA ";
    const EASE = " · ALIVIE";
    const OF = " DE ";
    const KM_IN_BAND = " KM NA FAIXA";
    const WORKS_IN_BAND = " TIROS NA FAIXA";
}
