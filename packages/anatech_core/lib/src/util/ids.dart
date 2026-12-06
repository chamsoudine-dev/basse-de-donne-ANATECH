import 'package:uuid/uuid.dart';

const _uuid = Uuid();

/// New time-ordered UUID (v7): unique without coordination, and index
/// friendly because consecutive ids are close in the B-tree.
String newId() => _uuid.v7();

/// New random UUID (v4), for secrets-free identifiers (devices, containers).
String newRandomId() => _uuid.v4();
