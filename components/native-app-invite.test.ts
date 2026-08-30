import { readFileSync } from 'fs';
import { join } from 'path';
import { APP_STORE_URL, GOOGLE_GROUP_JOIN_URL, PLAY_OPT_IN_URL } from '@/lib/app-links';

describe('Native app invite', () => {
  const invite = readFileSync(join(process.cwd(), 'components/native-app-invite.tsx'), 'utf8');
  const loader = readFileSync(join(process.cwd(), 'components/native-app-invite-loader.tsx'), 'utf8');
  const links = readFileSync(join(process.cwd(), 'lib/app-links.ts'), 'utf8');
  const layout = readFileSync(join(process.cwd(), 'app/layout.tsx'), 'utf8');

  it('sends iOS visitors to the App Store listing', () => {
    expect(APP_STORE_URL).toBe('https://apps.apple.com/us/app/pray-bh/id6795117101');
    expect(links).toContain('https://apps.apple.com/us/app/pray-bh/id6795117101');
    expect(invite).toContain('APP_STORE_URL');
  });

  it('sends Android visitors through the Google Group then Play opt-in', () => {
    expect(PLAY_OPT_IN_URL).toBe('https://play.google.com/apps/testing/bh.pray.app');
    expect(GOOGLE_GROUP_JOIN_URL).toBe('https://groups.google.com/g/praybh-testers');
    expect(links).toContain('https://play.google.com/apps/testing/bh.pray.app');
    expect(invite).toContain('GOOGLE_GROUP_JOIN_URL');
    expect(invite).toContain('PLAY_OPT_IN_URL');
  });

  it('hides when the site is already running as a standalone PWA', () => {
    expect(invite).toContain('(display-mode: standalone)');
    expect(invite).toContain('navigator as Navigator & { standalone?: boolean }');
    expect(invite).toContain('isStandaloneDisplay() || wasRecentlyDismissed()');
  });

  it('remembers dismissals for 7 days', () => {
    expect(invite).toContain('native-app-invite-dismissed-at');
    expect(invite).toContain('7 * 24 * 60 * 60 * 1000');
  });

  it('drops spring and bob motion when the user prefers reduced motion', () => {
    expect(invite).toContain('useReducedMotion');
    expect(invite).toContain('reduceMotion');
  });

  it('replaces the PWA prompt and does not add an iTunes Smart App Banner', () => {
    expect(layout).toContain('NativeAppInviteLoader');
    expect(layout).not.toContain('PWAInstallPrompt');
    expect(layout).not.toContain('apple-itunes-app');
    expect(loader).toContain('next/dynamic');
    expect(loader).toContain('ssr: false');
    expect(invite).not.toContain('window.open');
    expect(invite).toContain('SHOW_DELAY_MS = 1800');
  });
});
