// A URL scheme as in RFC 3986: a letter followed by letters, digits, `+`, `.` or `-`, then `:`.
const URL_SCHEME_PATTERN = /^[a-zA-Z][a-zA-Z0-9+.-]*:/;

/** Whether `url` starts with a URL scheme, e.g. `my-app:` or `https:`. */
export function hasUrlScheme(url: string): boolean {
  return URL_SCHEME_PATTERN.test(url);
}
