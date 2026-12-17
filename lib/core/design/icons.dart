import 'package:flutter/widgets.dart';
import 'phosphor.dart';

/// Icon vocabulary. Phosphor in two weights: Regular for UI chrome, Fill for
/// selected/active states. Constants only, so release builds can tree-shake
/// the icon fonts.
abstract final class AppIcons {
  // Navigation
  static const discover = PhosphorIconsRegular.compass;
  static const discoverOn = PhosphorIconsFill.compass;
  static const explore = PhosphorIconsRegular.mapTrifold;
  static const exploreOn = PhosphorIconsFill.mapTrifold;
  static const plan = PhosphorIconsRegular.sparkle;
  static const planOn = PhosphorIconsFill.sparkle;
  static const saved = PhosphorIconsRegular.heart;
  static const savedOn = PhosphorIconsFill.heart;
  static const trips = PhosphorIconsRegular.ticket;
  static const tripsOn = PhosphorIconsFill.ticket;

  // Actions
  static const back = PhosphorIconsRegular.caretLeft;
  static const backAndroid = PhosphorIconsRegular.arrowLeft;
  static const close = PhosphorIconsRegular.x;
  static const share = PhosphorIconsRegular.shareNetwork;
  static const shareIos = PhosphorIconsRegular.export;
  static const search = PhosphorIconsRegular.magnifyingGlass;
  static const filter = PhosphorIconsRegular.slidersHorizontal;
  static const arrowRight = PhosphorIconsRegular.arrowRight;
  static const arrowUpRight = PhosphorIconsRegular.arrowUpRight;
  static const caretRight = PhosphorIconsRegular.caretRight;
  static const caretDown = PhosphorIconsRegular.caretDown;
  static const plus = PhosphorIconsRegular.plus;
  static const minus = PhosphorIconsRegular.minus;
  static const check = PhosphorIconsBold.check;
  static const checkCircle = PhosphorIconsFill.checkCircle;
  static const trash = PhosphorIconsRegular.trash;
  static const send = PhosphorIconsFill.paperPlaneTilt;
  static const calendar = PhosphorIconsRegular.calendarBlank;
  static const calendarPlus = PhosphorIconsRegular.calendarPlus;
  static const bell = PhosphorIconsRegular.bell;
  static const bellOn = PhosphorIconsFill.bellRinging;
  static const list = PhosphorIconsRegular.listBullets;
  static const map = PhosphorIconsRegular.mapPin;
  static const mapOn = PhosphorIconsFill.mapPin;
  static const globe = PhosphorIconsRegular.globeHemisphereWest;
  static const user = PhosphorIconsRegular.user;
  static const users = PhosphorIconsRegular.users;
  static const gear = PhosphorIconsRegular.gear;
  static const signOut = PhosphorIconsRegular.signOut;
  static const info = PhosphorIconsRegular.info;
  static const warning = PhosphorIconsRegular.warningCircle;
  static const copy = PhosphorIconsRegular.copy;
  static const qr = PhosphorIconsRegular.qrCode;
  static const suitcase = PhosphorIconsRegular.suitcaseRolling;
  static const clock = PhosphorIconsRegular.clock;
  static const sun = PhosphorIconsRegular.sun;
  static const moon = PhosphorIconsRegular.moon;
  static const monitor = PhosphorIconsRegular.deviceMobile;
  static const star = PhosphorIconsFill.star;
  static const starOutline = PhosphorIconsRegular.star;
  static const quote = PhosphorIconsFill.quotes;
  static const play = PhosphorIconsFill.play;
  static const crosshair = PhosphorIconsRegular.crosshair;
  static const images = PhosphorIconsRegular.images;
  static const route = PhosphorIconsRegular.path;
  static const bed = PhosphorIconsRegular.bed;
  static const pace = PhosphorIconsRegular.personSimpleHike;
  static const group = PhosphorIconsRegular.usersThree;
  static const plane = PhosphorIconsRegular.airplaneTilt;
  static const thermometer = PhosphorIconsRegular.thermometerSimple;
  static const drop = PhosphorIconsRegular.drop;
  static const wind = PhosphorIconsRegular.wind;
  static const money = PhosphorIconsRegular.currencyCircleDollar;
  static const edit = PhosphorIconsRegular.pencilSimple;
  static const motion = PhosphorIconsRegular.waveSine;
  static const ruler = PhosphorIconsRegular.ruler;
  static const palette = PhosphorIconsRegular.palette;
  static const licence = PhosphorIconsRegular.fileText;
  static const cloudCheck = PhosphorIconsRegular.cloudCheck;
  static const upload = PhosphorIconsRegular.uploadSimple;
  static const reset = PhosphorIconsRegular.arrowCounterClockwise;
  static const google = PhosphorIconsBold.googleLogo;
  static const apple = PhosphorIconsFill.appleLogo;
  static const reddit = PhosphorIconsRegular.redditLogo;
  static const facebook = PhosphorIconsRegular.facebookLogo;
  static const envelope = PhosphorIconsRegular.envelopeSimple;
  static const lock = PhosphorIconsRegular.lockSimple;
  static const eye = PhosphorIconsRegular.eye;
  static const eyeOff = PhosphorIconsRegular.eyeSlash;
  static const database = PhosphorIconsRegular.database;
  static const sparkleFill = PhosphorIconsFill.sparkle;
  static const lightning = PhosphorIconsFill.lightning;
  static const leaf = PhosphorIconsRegular.leaf;
  static const shuffle = PhosphorIconsRegular.shuffle;

  static const _categories = <String, IconData>{
    'beaches': PhosphorIconsRegular.umbrellaSimple,
    'cities': PhosphorIconsRegular.buildings,
    'culture': PhosphorIconsRegular.bank,
    'adventure': PhosphorIconsRegular.mountains,
    'wildlife': PhosphorIconsRegular.pawPrint,
    'mountains': PhosphorIconsRegular.tree,
    'food': PhosphorIconsRegular.forkKnife,
    'romance': PhosphorIconsRegular.champagne,
    'nightlife': PhosphorIconsRegular.martini,
    'winter': PhosphorIconsRegular.snowflake,
  };

  static IconData category(String id) => _categories[id] ?? PhosphorIconsRegular.compass;

  static const _extras = <String, IconData>{
    'crown': PhosphorIconsRegular.crown,
    'shield': PhosphorIconsRegular.shieldCheck,
    'lightning': PhosphorIconsRegular.lightning,
    'sparkle': PhosphorIconsRegular.sparkle,
    'airplane': PhosphorIconsRegular.airplane,
    'helicopter': PhosphorIconsRegular.airplaneTilt,
    'balloon': PhosphorIconsRegular.balloon,
    'boat': PhosphorIconsRegular.boat,
    'camera': PhosphorIconsRegular.camera,
    'cooking': PhosphorIconsRegular.cookingPot,
    'drop': PhosphorIconsRegular.drop,
    'leaf': PhosphorIconsRegular.leaf,
    'mountains': PhosphorIconsRegular.mountains,
    'scissors': PhosphorIconsRegular.scissors,
    'snowflake': PhosphorIconsRegular.snowflake,
    'waves': PhosphorIconsRegular.waves,
    'wind': PhosphorIconsRegular.wind,
  };

  static IconData extra(String name) => _extras[name] ?? PhosphorIconsRegular.sparkle;
}
