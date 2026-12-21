/// Opens a web link in a new tab. Not available outside the web build.
bool openLink(String url) => false;

/// Payment hand-over works only in the web build.
bool postForm(String action, Map<String, String> fields, {bool newTab = false}) => false;

void storeTemp(String key, String value) {}

String? takeTemp(String key) => null;
