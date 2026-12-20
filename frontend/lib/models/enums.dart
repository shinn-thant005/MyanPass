enum ViewMode {
  standard('STANDARD', 'Standard'),
  profession('PROFESSION', 'Profession'),
  city('CITY', 'Current City'),
  originCity('ORIGIN_CITY', 'Origin City');

  const ViewMode(this.wireValue, this.label);

  final String wireValue;
  final String label;

  static ViewMode fromWire(String? value) {
    return ViewMode.values.firstWhere(
      (mode) => mode.wireValue.toUpperCase() == (value ?? '').toUpperCase(),
      orElse: () => ViewMode.standard,
    );
  }
}

enum AiStatus {
  localRuleEngine('LOCAL_RULE_ENGINE', 'LOCAL RULE ENGINE'),
  fastApiConnected('FASTAPI_AI_CONNECTED', 'FASTAPI AI CONNECTED'),
  degraded('DEGRADED', 'DEGRADED');

  const AiStatus(this.wireValue, this.badgeLabel);

  final String wireValue;
  final String badgeLabel;

  static AiStatus fromWire(String? value) {
    return AiStatus.values.firstWhere(
      (status) => status.wireValue.toUpperCase() == (value ?? '').toUpperCase(),
      orElse: () => AiStatus.localRuleEngine,
    );
  }
}

enum Severity {
  low('LOW', 'LOW'),
  medium('MEDIUM', 'MEDIUM'),
  high('HIGH', 'HIGH'),
  critical('CRITICAL', 'CRITICAL');

  const Severity(this.wireValue, this.label);

  final String wireValue;
  final String label;

  int get rank {
    switch (this) {
      case Severity.low:
        return 1;
      case Severity.medium:
        return 2;
      case Severity.high:
        return 3;
      case Severity.critical:
        return 4;
    }
  }

  static Severity fromWire(String? value) {
    return Severity.values.firstWhere(
      (s) => s.wireValue.toUpperCase() == (value ?? '').toUpperCase(),
      orElse: () => Severity.low,
    );
  }
}

enum EdgeType {
  fatherOf('FATHER_OF', 'Father'),
  motherOf('MOTHER_OF', 'Mother'),
  spouseOf('SPOUSE_OF', 'Spouse'),
  sameHousehold('SAME_HOUSEHOLD', 'Same HH'),
  crossHouseholdLink('CROSS_HOUSEHOLD_LINK', 'Cross-HH'),
  formerSpouseOf('FORMER_SPOUSE_OF', 'Divorced'),
  previousHouseholdLink('PREVIOUS_HOUSEHOLD_LINK', 'Prev. HH');

  const EdgeType(this.wireValue, this.label);

  final String wireValue;
  final String label;

  bool get isHistorical =>
      this == EdgeType.formerSpouseOf || this == EdgeType.previousHouseholdLink;

  static EdgeType fromWire(String? value) {
    return EdgeType.values.firstWhere(
      (e) => e.wireValue.toUpperCase() == (value ?? '').toUpperCase(),
      orElse: () => EdgeType.sameHousehold,
    );
  }
}

enum RecordStatus {
  active('ACTIVE', 'Active'),
  movedOut('MOVED_OUT', 'Moved Out'),
  deceased('DECEASED', 'Deceased');

  const RecordStatus(this.wireValue, this.label);

  final String wireValue;
  final String label;

  static RecordStatus fromWire(String? value) {
    return RecordStatus.values.firstWhere(
      (s) => s.wireValue.toUpperCase() == (value ?? '').toUpperCase(),
      orElse: () => RecordStatus.active,
    );
  }
}

enum LookupType {
  nrc('NRC', 'e.g. 12/TaMaNa(N)142856'),
  serialNumber('Household Serial', 'e.g. HH-101');

  const LookupType(this.label, this.hint);

  final String label;
  final String hint;
}

enum RelationDirection {
  up('UP', 'Parents'),
  down('DOWN', 'Children'),
  left('LEFT', 'Spouse / Siblings'),
  right('RIGHT', 'Linked Household'),
  all('ALL', 'All Relations');

  const RelationDirection(this.wireValue, this.tooltip);

  final String wireValue;
  final String tooltip;
}

enum RelationType {
  father('FATHER', 'Father'),
  mother('MOTHER', 'Mother'),
  spouse('SPOUSE', 'Spouse');

  const RelationType(this.wireValue, this.label);

  final String wireValue;
  final String label;
}

enum CanvasDisplayMode {
  genogram('Genogram'),
  cards('Cards');

  const CanvasDisplayMode(this.label);

  final String label;
}

enum AppSection {
  aiChat('AI Chat'),
  records('Records'),
  scanAdd('Scan & Add'),
  linkageGraph('Linkage Graph'),
  crossCheck('Cross-Check'),
  history('History');

  const AppSection(this.title);

  final String title;
}

enum HouseholdRecordStatus {
  active('ACTIVE', 'Active'),
  movedOut('MOVED_OUT', 'Moved Out'),
  archived('ARCHIVED', 'Archived');

  const HouseholdRecordStatus(this.wireValue, this.label);

  final String wireValue;
  final String label;

  static HouseholdRecordStatus fromWire(String? value) {
    return HouseholdRecordStatus.values.firstWhere(
      (s) => s.wireValue.toUpperCase() == (value ?? '').toUpperCase(),
      orElse: () => HouseholdRecordStatus.active,
    );
  }
}

enum MaritalStatusFilter {
  current('CURRENT', 'Married'),
  divorced('DIVORCED', 'Divorced'),
  widowed('WIDOWED', 'Widowed');

  const MaritalStatusFilter(this.wireValue, this.label);

  final String wireValue;
  final String label;
}

enum MembershipStatusFilter {
  current('CURRENT', 'Current Member'),
  previous('PREVIOUS', 'Previous Member');

  const MembershipStatusFilter(this.wireValue, this.label);

  final String wireValue;
  final String label;
}

enum VerificationStatus {
  completed('COMPLETED', 'Completed'),
  degraded('DEGRADED', 'Degraded'),
  failed('FAILED', 'Failed');

  const VerificationStatus(this.wireValue, this.label);

  final String wireValue;
  final String label;

  static VerificationStatus fromWire(String? value) {
    return VerificationStatus.values.firstWhere(
      (s) => s.wireValue.toUpperCase() == (value ?? '').toUpperCase(),
      orElse: () => VerificationStatus.completed,
    );
  }
}
