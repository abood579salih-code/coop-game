# Play CAPERS with friends

CAPERS is a 4-player online co-op game for Windows (keyboard and mouse). One person **hosts**, up to 3 friends **join**. Everyone needs the game folder. Only the host needs to share an address.

## 1. Get the game

The owner sends you a zip file (for example `CAPERS-windows.zip`).

1. Save it somewhere simple, like your Desktop.
2. Right-click the zip, choose **Extract All**, then open the new folder.
3. Double-click `CAPERS.exe`.

Windows may show a blue "Windows protected your PC" box because the game is not signed. Click **More info**, then **Run anyway**. Only do this for a zip you got directly from your friend.

Everyone must use the **same version**. If you can't connect, ask the host for the newest zip.

## 2. The easy way: Tailscale (no router settings)

Tailscale is a free app that puts you and your friends on a private network, so nobody has to touch router settings. Do this once.

1. Everyone installs Tailscale from tailscale.com/download and signs in.
2. The host invites each friend to their Tailscale network (Tailscale admin page, **Users**, **Invite**), or each friend shares their device with the host. Ask the owner if unsure.
3. The host opens the Tailscale icon near the clock and copies their address. It looks like `100.x.y.z`.

## 3. Host a game

1. Open CAPERS. Type your name.
2. Leave **Port** as `7777`.
3. Pick the **Level** (the first one, "Level 01: Opening Night", is the real heist) and tell your friends which one.
4. Click **Host**.
5. Send your friends your Tailscale address (the `100.x.y.z` one).
6. Windows will ask about the firewall. Tick **Private networks** and click **Allow access**.

## 4. Join a game

1. Open CAPERS. Type your name.
2. In **Host IP**, type the address the host gave you (for example `100.64.12.34`).
3. Leave **Port** as `7777` unless the host says otherwise.
4. Pick the **same Level** as the host. A different level does not line up with the host and the game breaks.
5. Click **Join**.

## Without Tailscale (port forwarding)

Only if you really can't use Tailscale. The host must forward **UDP port 7777** on their router to their PC, then give friends their public IP (search "what is my IP"). This varies by router and some internet providers block it. Tailscale is easier.

On the same Wi-Fi or home network, friends can just use the host's local address (run `ipconfig` and look for "IPv4 Address", like `192.168.1.20`).

## Common fixes

- **Join does nothing or times out.** Check the IP for typos. Make sure the host already clicked Host. Make sure Tailscale shows as connected for both of you.
- **Firewall box never appeared or you clicked Cancel.** Open Windows Security, **Firewall & network protection**, **Allow an app through firewall**, find CAPERS, tick **Private** and **Public**. Or just run the game again after deleting its old firewall rule.
- **"Port already in use."** Close any other CAPERS window, or have the host pick another port (like 7778) and tell everyone.
- **Different versions or levels.** Everyone needs the exact same zip and the same Level.
- **Game is laggy for others.** Lag depends mostly on the host's internet upload. The best-connected player should host.
- **Still stuck.** Ping the host. They can run `CAPERS.exe` from a terminal to see the log.

From a terminal you can skip the menu: `CAPERS.exe -- --host --port=7777 --level=level_01 --name=Kiko`, and friends use `CAPERS.exe -- --join=<address> --port=7777 --level=level_01 --name=Rin`.

The credits (sound, fonts) are on the **Credits** button of the main menu.

Voice chat is not in the game yet. Use Discord or similar on the side.
