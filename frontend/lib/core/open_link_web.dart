import 'package:web/web.dart' as web;

/// Opens a web link in a new browser tab.
bool openLink(String url) {
  web.window.open(url, '_blank');
  return true;
}

/// Sends the browser to [action] with a POST form (used to hand over to the payment page).
bool postForm(String action, Map<String, String> fields, {bool newTab = false}) {
  final form = web.HTMLFormElement()
    ..method = 'POST'
    ..action = action;
  if (newTab) form.target = '_blank';
  fields.forEach((k, v) {
    form.appendChild(
      web.HTMLInputElement()
        ..type = 'hidden'
        ..name = k
        ..value = v,
    );
  });
  web.document.body!.appendChild(form);
  form.submit();
  return true;
}

/// Keeps a value for this browser tab only, until [takeTemp] reads it once.
void storeTemp(String key, String value) => web.window.sessionStorage.setItem(key, value);

String? takeTemp(String key) {
  final v = web.window.sessionStorage.getItem(key);
  web.window.sessionStorage.removeItem(key);
  return v;
}
