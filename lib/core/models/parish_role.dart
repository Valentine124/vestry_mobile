enum ParishRole { chairman, minister, treasurer, viewer }

abstract final class ParishRoleParser {
  static ParishRole parse(Object? value) => switch (value?.toString()) {
    'CHAIRMAN' => ParishRole.chairman,
    'MINISTER' => ParishRole.minister,
    'TREASURER' => ParishRole.treasurer,
    _ => throw FormatException('Unknown parish role: $value'),
  };
}

extension ParishRoleLabel on ParishRole {
  String get label => switch (this) {
    ParishRole.chairman => 'Chairman',
    ParishRole.minister => 'Minister',
    ParishRole.treasurer => 'Treasurer',
    ParishRole.viewer => 'Parish member',
  };
}
