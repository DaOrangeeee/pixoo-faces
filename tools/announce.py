"""Posts a new version in the Discord server. GitHub runs it after a release.
The address to post to comes from the DISCORD_WEBHOOK secret and is never printed.
Try it without posting: python tools/announce.py --show"""
import json, os, re, sys, urllib.error, urllib.request

REPO = 'DaOrangeeee/pixoo-faces'
RAW = f'https://raw.githubusercontent.com/{REPO}/main/docs/'


def ask(url, data=None):
    q = urllib.request.Request(url, data=data, headers={'User-Agent': 'PixooFaces', 'Content-Type': 'application/json'})
    with urllib.request.urlopen(q, timeout=30) as r:
        return r.read()


def message(release):
    notes = release['body'].replace('\r\n', '\n').split('\n---\n')[0]
    # what the post says itself in its own fields
    parts = [p for p in notes.split('\n\n') if not re.match(r'\*\*(New here|Updating)\?\*\*', p.strip())]
    text = '\n\n'.join(parts).strip()
    if len(text) > 3500:
        text = text[:3500].rsplit('\n', 1)[0] + '\n...'
    return {
        # its name and picture are the ones set in Discord
        'allowed_mentions': {'parse': []},
        'embeds': [
            {'color': 0xFFC03A, 'image': {'url': RAW + 'news.png'}},
            {'color': 0xFFC03A, 'title': f"{release['name']} is out \U0001F389", 'url': release['html_url'], 'description': text,
             'fields': [
                 {'name': '\U0001F504 You have the app', 'value': 'Open it and choose **Update and restart**.', 'inline': True},
                 {'name': '\u2B07\uFE0F New here', 'value': f"[Download it]({release['html_url']})", 'inline': True}]}]}


def main():
    m = message(json.loads(ask(f'https://api.github.com/repos/{REPO}/releases/latest')))
    if '--show' in sys.argv:
        print(json.dumps(m, indent=2))
        return
    hook = os.environ.get('DISCORD_WEBHOOK', '').strip()
    if not hook:
        print('No DISCORD_WEBHOOK secret, so nothing was posted.')
        return
    if not re.fullmatch(r'https://(\w+\.)?discord(app)?\.com/api/webhooks/\d+/[\w-]+', hook):
        sys.exit('The DISCORD_WEBHOOK secret is not a Discord webhook address.')
    try:
        ask(hook + '?wait=true', json.dumps(m).encode())
    except urllib.error.HTTPError as e:
        sys.exit(f'Discord said no: {e.code} {e.read().decode(errors="replace")[:300]}')
    except urllib.error.URLError as e:
        sys.exit(f'Discord could not be reached: {type(e.reason).__name__}')       # not the whole error, which can hold the address
    print('Posted.')


if __name__ == '__main__':
    main()
