String? _saved;

String? readSoloStore() => _saved;
void writeSoloStore(String value) => _saved = value;
void clearSoloStore() => _saved = null;
