import 'package:rive/rive.dart';

/// Canonical asset packages & artboards for DePouch: UNBOUND.
enum DepouchMotionAsset {
  pouchDissolution(
    id: 'pouch_dissolution',
    title: 'Signature Pouch Dissolution',
    assetPath: 'assets/rive/depouch_signatures.riv',
    artboardName: 'PouchDissolution',
    stateMachineName: 'PouchDissolutionSM',
    usesGpuCanvas: true,
  ),
  habitAtlas(
    id: 'habit_atlas',
    title: 'Living Habit Atlas',
    assetPath: 'assets/rive/depouch_atlas.riv',
    artboardName: 'HabitAtlas',
    stateMachineName: 'HabitAtlasSM',
    usesGpuCanvas: false,
  ),
  cravingWave(
    id: 'craving_wave',
    title: 'Craving Wave',
    assetPath: 'assets/rive/depouch_shaders.riv',
    artboardName: 'CravingWave',
    stateMachineName: 'CravingWaveSM',
    usesGpuCanvas: true,
  ),
  copingLab(
    id: 'coping_lab',
    title: 'Tactile Coping Lab',
    assetPath: 'assets/rive/depouch_shaders.riv',
    artboardName: 'CopingLab',
    stateMachineName: 'CopingLabSM',
    usesGpuCanvas: true,
  ),
  dailyBudgetRing(
    id: 'daily_budget_ring',
    title: 'Daily Budget Ring',
    assetPath: 'assets/rive/depouch_hud.riv',
    artboardName: 'DailyBudgetRing',
    stateMachineName: 'DailyBudgetRingSM',
    usesGpuCanvas: false,
  ),
  freedomRehearsal(
    id: 'freedom_rehearsal',
    title: 'Freedom Rehearsal',
    assetPath: 'assets/rive/depouch_signatures.riv',
    artboardName: 'FreedomRehearsal',
    stateMachineName: 'FreedomRehearsalSM',
    usesGpuCanvas: false,
  ),
  milestoneRelease(
    id: 'milestone_release',
    title: 'Milestone Release',
    assetPath: 'assets/rive/depouch_signatures.riv',
    artboardName: 'MilestoneRelease',
    stateMachineName: 'MilestoneReleaseSM',
    usesGpuCanvas: false,
  ),
  planReveal(
    id: 'plan_reveal',
    title: 'Personalized Plan Reveal',
    assetPath: 'assets/rive/depouch_signatures.riv',
    artboardName: 'PlanReveal',
    stateMachineName: 'PlanRevealSM',
    usesGpuCanvas: false,
  ),
  freedomIdentity(
    id: 'freedom_identity',
    title: 'Freedom Identity',
    assetPath: 'assets/rive/depouch_shaders.riv',
    artboardName: 'FreedomIdentity',
    stateMachineName: 'FreedomIdentitySM',
    usesGpuCanvas: true,
  ),
  cravingRadar(
    id: 'craving_radar',
    title: 'Craving Radar',
    assetPath: 'assets/rive/depouch_atlas.riv',
    artboardName: 'CravingRadar',
    stateMachineName: 'CravingRadarSM',
    usesGpuCanvas: false,
  ),
  insightBeacon(
    id: 'insight_beacon',
    title: 'Insight Beacon',
    assetPath: 'assets/rive/depouch_hud.riv',
    artboardName: 'InsightBeacon',
    stateMachineName: 'InsightBeaconSM',
    usesGpuCanvas: false,
  ),
  launchSplash(
    id: 'launch_splash',
    title: 'Launch Icon Splash',
    assetPath: 'assets/rive/depouch_splash.riv',
    artboardName: 'LaunchSplash',
    stateMachineName: 'LaunchSplashSM',
    usesGpuCanvas: true,
  );

  const DepouchMotionAsset({
    required this.id,
    required this.title,
    required this.assetPath,
    required this.artboardName,
    required this.stateMachineName,
    required this.usesGpuCanvas,
  });

  final String id;
  final String title;
  final String assetPath;
  final String artboardName;
  final String stateMachineName;
  final bool usesGpuCanvas;
}

enum CopingLabToolMode {
  unravel('unravel'),
  disperse('disperse'),
  ripple('ripple'),
  unbind('unbind');

  const CopingLabToolMode(this.wireName);
  final String wireName;
}

enum DissolutionStage {
  intact('intact'),
  tension('tension'),
  separating('separating'),
  dissolving('dissolving'),
  released('released'),
  dispersed('dispersed');

  const DissolutionStage(this.wireName);
  final String wireName;
}

enum CravingBreathPhase {
  idle('idle'),
  inhale('inhale'),
  inhaleTopUp('inhaleTopUp'),
  hold('hold'),
  exhale('exhale'),
  rest('rest');

  const CravingBreathPhase(this.wireName);
  final String wireName;
}

enum MilestoneTier {
  day1('day1'),
  day3('day3'),
  day7('day7'),
  day14('day14'),
  day30('day30'),
  custom('custom');

  const MilestoneTier(this.wireName);
  final String wireName;
}

/// Safe ViewModel property writer helpers that record missing bindings cleanly.
class MotionBindingWriter {
  MotionBindingWriter(this.vm);

  final ViewModelInstance vm;
  final List<String> missing = <String>[];

  void setBool(String name, bool value) {
    final prop = vm.boolean(name);
    if (prop == null) {
      missing.add('bool:$name');
      return;
    }
    prop.value = value;
  }

  void setNumber(String name, double value) {
    final prop = vm.number(name);
    if (prop == null) {
      missing.add('number:$name');
      return;
    }
    prop.value = value;
  }

  void setEnum(String name, String value) {
    final prop = vm.enumerator(name);
    if (prop == null) {
      missing.add('enum:$name');
      return;
    }
    prop.value = value;
  }

  void setString(String name, String value) {
    final prop = vm.string(name);
    if (prop == null) {
      missing.add('string:$name');
      return;
    }
    prop.value = value;
  }

  void fireTrigger(String name) {
    final prop = vm.trigger(name);
    if (prop == null) {
      missing.add('trigger:$name');
      return;
    }
    prop.trigger();
  }
}
