import Toybox.Graphics;
import Toybox.WatchUi;

module Palette {
    const BG = Graphics.COLOR_BLACK;
    const TXT = 0xE8ECEF;
    const SOFT = 0xC9CDD1;
    const DIM = 0x8A949F;
    const GRAY = 0x5C6168;
    const FAINT = 0x3A4048;
    const LILAC = 0xB586F4;
    const LILAC_DIM = 0x574470;
    const LIME = 0xC8F05A;
    const LIME_BG = 0x1A2210;
    const REST = 0x5C9DF0;
    const YELLOW = 0xFFC24C;
}

module RunKeys {
    const RUN = "run";
    const VERSION = "v";
    const DAY = "day";
    const TOTAL = "total";
    const STEPS = "steps";
    const BLOCKS = "blocks";
    const LABEL = "label";
}

module StepPos {
    const KIND = 0;
    const METERS = 1;
    const SECONDS = 2;
    const SLOW = 3;
    const FAST = 4;
    const BLOCK = 5;
    const TERRAIN = 6;
    const REP = 7;
    const REPS = 8;
    const RESERVED = 9;
    const ZONE = 10;
    const SIZE = 11;
}

module BlockPos {
    const KIND = 0;
    const METERS = 1;
    const SLOW = 2;
    const FAST = 3;
    const REPS = 4;
    const NAME = 5;
    const SIZE = 6;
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

module BlockKind {
    const WARMUP = 0;
    const STEADY = 1;
    const SERIES = 2;
    const JOG = 3;
    const COOLDOWN = 4;
    const MAX = 4;
}

module Terrain {
    const NONE = 0;
    const UP = 1;
    const FLAT = 2;
    const DOWN = 3;
    const MAX = 3;
}

module RunLimits {
    const VERSION = 2;
    const MAX_STEPS = 80;
    const MAX_BLOCKS = 20;
    const MAX_BLOCK_NAME = 12;
    const MAX_METERS = 50000;
    const MAX_SECONDS = 7200;
    const MIN_PACE = 120;
    const MAX_PACE = 900;
    const MAX_TOTAL = 200000;
    const MAX_LABEL = 14;
    const MAX_ZONE = 5;
}

module RepState {
    const ON_PACE = 0;
    const OFF_PACE = 1;
    const CURRENT = 2;
    const PENDING = 3;
}

module BlockWindow {
    const SIZE = 4;
    const BEFORE = 1;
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

module PaceRules {
    const WINDOW_MS = 30000;
    const BUFFER = 40;
    const MIN_WORK_METERS = 30;
    const MIN_WINDOW_METERS = 10;
    const MAX_SHOWN = 1800;
}

module DurationCheck {
    const METERS = 5;
    const SECONDS = 2;
    const CENTI = 100;
    const MILLI = 1000;
}

module Net {
    const URL = "https://loop.aglv.dev/api/v1/watch/readiness?run=1";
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

module TimeText {
    const SECONDS_UNTIL = 120;
}

module Obscure {
    const ALL = WatchUi.DataField.OBSCURE_TOP | WatchUi.DataField.OBSCURE_BOTTOM | WatchUi.DataField.OBSCURE_LEFT | WatchUi.DataField.OBSCURE_RIGHT;
}

module Layout {
    const BASE = 454.0;
    const FULL_FRACTION = 0.7;
    const TOP = 56;
    const SIDE = 46;
    const ROW_INSET = 22;
    const GAP = 10;
    const HEADER_H = 27;
    const ROW_H = 31;
    const DETAIL_H = 27;
    const CARD_PAD_X = 16;
    const CARD_PAD_Y = 10;
    const CARD_GAP = 8;
    const CARD_RADIUS = 16;
    const BAR_H = 10;
    const SEG_GAP = 6;
    const SEG_GAP_TIGHT = 3;
    const SEG_TIGHT_FROM = 10;
    const NAME_GAP = 12;
    const CHECK_W = 18;
    const CHECK_GAP = 8;
    const CHECK_PEN = 3;
    const CHECK_KNEE = 0.35;
    const CHECK_DROP = 0.3;
    const CHECK_RISE = 0.4;
    const PAGE_MS = 4000;
}

module Words {
    const SEP = " · ";
    const KM = " km";
    const M = " m";
    const S = " s";
    const DASH = "–";
    const COMMA = ",";
    const SPACE = " ";
    const SLASH = "/";
    const ELLIPSIS = "…";
    const NO_PACE = "-:--";
    const OF = " de ";
    const UNTIL = " até km ";
    const LEFT = "Faltam ";
    const LEFT_INLINE = "faltam ";
    const NO_BAND = "livre";
    const DONE = "Treino concluído";
    const WORK = "Tiro";
    const STRIDE = "Stride";
    const JOG = "Trote";
    const PAUSE = "Pausa";
    const WARMUP = "Aquecimento";
    const COOLDOWN = "Desaquecimento";
    const REST = "Descanso";
    const RUN = "Corrida";
    const FREE_RUN = "Corrida livre";
    const UP = "Subida";
    const FLAT = "Plano";
    const DOWN = "Descida";
    const WAIT_GPS = "Aguardando GPS";
    const GPS_READY = "GPS pronto";
}

(:debug)
module DemoScene {
    const NONE = 0;
    const SERIES = 1;
    const COURSE = 2;
    const NO_PLAN = 3;
    const DONE = 4;
    const SHOWN = NONE;
}

(:debug)
module DemoTick {
    const SECONDS = 5;
}
