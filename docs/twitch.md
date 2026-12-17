# Adopt a Creature

Open **Options → Gameplay → Twitch · Adopt a Creature**. For a local game, enter a name and press **Add viewer**. Repeat for up to five names. Use letters A–Z, digits or underscores, up to 25 characters. **Clear** empties the roster.

## Live chat

On a configured desktop build, choose **Connect Twitch** and approve chat reading in the browser as the broadcaster. Keep the authorization page off stream. If the browser did not open, choose **Open Twitch**. Check the connected channel shown in Options. Connecting replaces any manual names.

Tell viewers “Type !join once to adopt a creature. Type !leave to give it back.” A third command, `!deaths`, shows on the game screen how many adopted creatures the viewer has lost this session. Nothing else in chat counts. The first five distinct accounts get slots. If full, try again after someone leaves. The game shows Twitch logins, shortening longer ones above creatures. Viewers cannot supply custom captions. **Clear** lets everyone join again. **Disconnect Twitch** stops listening and removes all names.

These controls take effect immediately. The roster and credentials stay in memory for this game session only. Reconnect after restarting. The game reads chat through Twitch EventSub and never posts to chat. A network interruption can lose commands. Check the roster and repeat a missed command after reconnecting.

## Who gets a creature?

- One viewer gets one creature per battle, even with a full army. Existing friendly creatures are eligible immediately.
- In duels, including Draft Arena and Expedition battles, a viewer whose creature dies or leaves play is out until the next battle. Leaving and joining again does not give a second creature. The name stays with its creature if the enemy takes it over. New creatures go to viewers who have not had one yet, and anyone who missed out goes first in the next battle.
- In Autochess, names follow deployed units during preparation and battle on your board. A defeated unit keeps its viewer for the next round if everyone has a place. When someone is waiting, the next round starts with them. Each round is a battle of its own. During preparation, benching, selling or losing a unit to a merge frees its viewer for another one. An evolved unit that keeps its ID keeps its name.
- The game counts every adopted creature that dies. In Autochess, one that rises again in the same battle does not count. `!deaths` and the list in Options show the total. It survives `!leave`, **Clear** and reconnecting, and is gone when the game closes.
- Names are local overlays. They never change combat, saves or multiplayer state. Duel demos and replays skip adoption.

## Developer setup for a separate Twitch app

Demiurges already includes its public client ID. Streamers can skip these steps. Follow them only if you want to use your own Twitch application.

1. [Register a Twitch application](https://dev.twitch.tv/console/apps) as **Public**. Twitch suggests `http://localhost:3000` for the required redirect URL for [device authorization](https://dev.twitch.tv/docs/authentication/getting-tokens-oauth/#device-code-grant-flow). No local server is needed.
2. Set `client_id` under `[twitch]` in `game/project.godot` before exporting desktop builds. Use only the public client ID. Never include an app secret or user token.
3. For a local test, set `$env:DEMIURGES_TWITCH_CLIENT_ID = "your-public-client-id"` in PowerShell before starting Godot from that shell. This overrides the bundled ID. With neither ID configured, only manual names are available.
4. Sign in, send `!join` from a viewer account, summon a friendly creature, then send `!leave`. Check the name appears and disappears. The only required permission is `user:read:chat` for [channel.chat.message](https://dev.twitch.tv/docs/eventsub/reference/chat/).

Run `godot --headless --path game --script ../tools/twitch_check.gd` for simulated authorization, EventSub delivery, roster, rotation and death count checks without a Twitch account.
