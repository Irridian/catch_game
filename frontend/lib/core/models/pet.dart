class Pet {
  final String id;
  final String name;
  final String description;
  final List<String> traits;
  final String cutoutUrl;
  final String rarity;
  final String? userId;
  final int? dbCharm;
  final int? dbSpeed;
  final int? dbMight;
  final bool isBird;
  final String animalType;
  final DateTime? injuredUntil;
  final DateTime? lastWalkTime;
  final int level;
  final int experience;
  final int statPoints;
  final int battlesWon;
  final int battlesLost;
  final int defendsWon;
  final int defendsLost;

  final int? dbWalkBuffValue;

  Pet({
    required this.id,
    required this.name,
    required this.description,
    required this.traits,
    required this.cutoutUrl,
    required this.rarity,
    required this.isBird,
    required this.animalType,
    this.userId,
    this.dbCharm,
    this.dbSpeed,
    this.dbMight,
    this.dbWalkBuffValue,
    this.injuredUntil,
    this.lastWalkTime,
    this.level = 1,
    this.experience = 0,
    this.statPoints = 0,
    this.battlesWon = 0,
    this.battlesLost = 0,
    this.defendsWon = 0,
    this.defendsLost = 0,
  });

  /// Calculates bird passive buff percentage (1% to 15% based on rarity or dbWalkBuffValue)
  int get birdBuffValue {
    if (dbWalkBuffValue != null && dbWalkBuffValue! > 0) return dbWalkBuffValue!;
    switch (rarity.toLowerCase()) {
      case 'stray':
        return 5;
      case 'explorer':
        return 8;
      case 'aristocrat':
        return 11;
      case 'phantom':
        return 14;
      case 'foundling':
      default:
        return 2;
    }
  }

  int get charm {
    if (dbCharm != null) return dbCharm!;
    final int hash = id.hashCode;
    return (hash % 40) + 60;
  }

  int get speed {
    if (dbSpeed != null) return dbSpeed!;
    final int hash = id.hashCode;
    return ((hash >> 2) % 50) + 50;
  }

  int get might {
    if (dbMight != null) return dbMight!;
    final int hash = id.hashCode;
    return ((hash >> 4) % 45) + 55;
  }

  int get experienceNeeded => 300 + (level - 1) * 150;

  bool get isInjured => injuredUntil != null && injuredUntil!.toUtc().isAfter(DateTime.now().toUtc());

  bool get isResting => lastWalkTime != null && DateTime.now().toUtc().difference(lastWalkTime!.toUtc()).inHours < 24;
}
