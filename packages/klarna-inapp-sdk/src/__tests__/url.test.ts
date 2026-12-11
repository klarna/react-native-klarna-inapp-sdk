import { hasUrlScheme } from '../utils/url';

describe('hasUrlScheme', () => {
  it.each(['my-app://redirect', 'https://example.com', 'a+b.c-d:x'])(
    'accepts %p',
    (url) => expect(hasUrlScheme(url)).toBe(true)
  );

  it.each(['', 'tok-123', 'example.com/signin', '1app://x', '://x'])(
    'rejects %p',
    (url) => expect(hasUrlScheme(url)).toBe(false)
  );
});
