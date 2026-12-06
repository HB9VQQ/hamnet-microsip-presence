# hamnet-microsip-presence

**Online/Offline-Anzeige für HAMNET-SIP-Telefonie in [MicroSIP](https://www.microsip.org/)**
*Online/offline status for HAMNET SIP telephony in MicroSIP* — [English below](#english)

![MicroSIP Kontakte mit Status](microsip.png)

---

## Deutsch

### Was es tut
Ein kleines PowerShell-Skript läuft im Hintergrund auf deinem Windows-PC und stellt MicroSIP unter
`http://localhost:8088/` ein Telefonbuch bereit, **mit Status pro Teilnehmer**:

- 🟢 **online**: an einer HAMNET-Telefonanlage angemeldet. Unter „Information“ steht, an welcher (z.B. `Online @ freepbx.db0htv`).
- 🔴 **offline**: bekannt, aber gerade nicht angemeldet.

MicroSIP lädt die Liste alle 2 Minuten neu. Es braucht keine Presence-Unterstützung der Telefonanlage
(kein SIP-SUBSCRIBE), und das funktioniert über alle Anlagen im HAMNET-Verbund hinweg (DE, AT, PT, CH, IT, …).

### Woher die Daten kommen
| Was | Quelle |
|---|---|
| Wer ist gerade angemeldet | CQ0ELX „Combined Peers Status“ (CT7AFY): alle angemeldeten Telefone der PBX im HAMNET-DUNDi-Verbund |
| Teilnehmer DB0HTV Frankfurt | `pbx.db0htv.de` |
| Österreichisches HAMNET-Telefonbuch | `44.143.70.8/phonebook` |
| Teilnehmer CQ0ELX Lissabon | `44.146.0.195:82/status/phonebook.xml` |

Teilnehmer von Anlagen ohne öffentliche Teilnehmerliste (z.B. DB0SDA, DB0KO, DB0FS) merkt sich das Skript,
sobald sie einmal online waren (`hamnet-seen.json`, bleibt lokal).

### Voraussetzungen
- Windows 10/11 mit Windows PowerShell 5.1 (vorinstalliert)
- Zugang zum HAMNET (HF-Zugang oder VPN) und ein SIP-Konto bei einer HAMNET-Telefonanlage
- MicroSIP

### Installation
1. Repository als ZIP herunterladen und z.B. nach `C:\HAMNET\` entpacken.
2. PowerShell öffnen (ohne Admin-Rechte) und ausführen:
   ```powershell
   powershell -ExecutionPolicy Bypass -File C:\HAMNET\install-autostart.ps1
   ```
   Damit startet das Skript sofort und ab jetzt bei jeder Anmeldung, ohne sichtbares Fenster.
3. Test: `http://localhost:8088/` im Browser öffnen. Es sollte JSON erscheinen.
4. MicroSIP → **Settings** → **Directory of Users**: `http://localhost:8088/` → Save → MicroSIP neu starten.

**Nummernformat:** Im DUNDi-Verbund (DB0HTV, DB0FS, DB0SDA, CQ0ELX, …) wählt man **ohne** `00` (z.B. `312200337440`),
bei HAMSIP in Österreich **mit** `00` (z.B. `00633220925231`). Standard im Skript ist ohne `00`.
Wer bei einem österreichischen HAMSIP-Registrar angemeldet ist, setzt oben im Skript `$NumberPrefix = '00'`.

Nur falls du es später wieder loswerden willst (nicht Teil der Installation): `powershell -ExecutionPolicy Bypass -File C:\HAMNET\install-autostart.ps1 -Remove`

### Prüfen und Fehlersuche
Skript sichtbar starten, damit Warnungen angezeigt werden:
```powershell
powershell -ExecutionPolicy Bypass -File C:\HAMNET\hamnet-presence.ps1
```
In einem zweiten PowerShell-Fenster:
```powershell
$j = Invoke-RestMethod http://localhost:8088/; "Kontakte: $($j.items.Count)  Online: $(($j.presence | ? status -eq 'online').Count)"
```

### Eigene Teilnehmerliste ergänzen
Hat deine Telefonanlage eine Seite mit allen Teilnehmern, trag sie oben im Skript in `$MemberLists` ein.
Erkannt werden HTML-Tabellen (`<td>Name</td><td>Nummer</td>`), Snom-XML und Grandstream-XML.
Pull Requests mit weiteren Quellen sind willkommen.

### Grenzen
- „Online“ heisst nur „angemeldet“. Ob jemand gerade telefoniert, wird nicht angezeigt.
- **Online heisst nicht automatisch erreichbar.** Ob ein Anruf durchkommt, hängt davon ab, ob deine eigene Telefonanlage
  eine Route zur Anlage des Angerufenen hat. Das deutsche DUNDi-Netz und das österreichische HAMSIP-System sind
  zum Beispiel nicht von jeder Anlage aus gegenseitig erreichbar. Kommt beim Anruf eine Ansage wie
  „Eine Verbindung mit der gewählten Nummer ist nicht möglich“ oder „Decline“, frag den Sysop deiner Anlage.
- Direktwahl an der eigenen Anlage vorbei (`nummer@server`) ist kein Ersatz: Viele Anlagen lehnen sie ab (403),
  und hinter NAT fehlt meist der Ton.
- Verliert CQ0ELX kurz die Verbindung zu einer Anlage, erscheinen deren Teilnehmer so lange offline.
- Das Skript hängt vom Format der Quellseiten ab. Ändern die Betreiber es, muss das Skript angepasst werden.
- Selbst angelegte MicroSIP-Kontakte bleiben grau.

### Dank
An CT7AFY (CQ0ELX), die Betreiber von DB0HTV (DG3FBL, DL1XM) und des österreichischen HAMNET-Telefonbuchs,
deren öffentliche Listen das möglich machen. Die Quellen werden höchstens alle 5 Minuten abgerufen.

---

## English

### What it does
A small PowerShell script runs in the background on your Windows PC and serves MicroSIP a phonebook at
`http://localhost:8088/`, **with a status for each user**:

- 🟢 **online**: registered at a HAMNET PBX. The PBX is shown under "Information" (e.g. `Online @ freepbx.db0htv`).
- 🔴 **offline**: known, but currently not registered.

MicroSIP reloads the list every 2 minutes. The PBX does not need to support presence (no SIP SUBSCRIBE),
and it works across all PBXs in the HAMNET network (DE, AT, PT, CH, IT, …).

### Data sources
| What | Source |
|---|---|
| Who is registered | CQ0ELX "Combined Peers Status" (CT7AFY): all registered phones in the HAMNET DUNDi network |
| DB0HTV Frankfurt users | `pbx.db0htv.de` |
| Austrian HAMNET phonebook | `44.143.70.8/phonebook` |
| CQ0ELX Lisboa users | `44.146.0.195:82/status/phonebook.xml` |

Users of PBXs without a public member list are remembered once they have been seen online (`hamnet-seen.json`, kept locally).

### Requirements
Windows 10/11 with Windows PowerShell 5.1, HAMNET access (RF or VPN), a SIP account on a HAMNET PBX, MicroSIP.

### Installation
1. Download the repository as ZIP and extract it to e.g. `C:\HAMNET\`.
2. In PowerShell (no admin rights needed):
   ```powershell
   powershell -ExecutionPolicy Bypass -File C:\HAMNET\install-autostart.ps1
   ```
   The script starts now and at every logon, without a visible window.
3. Check: open `http://localhost:8088/` in a browser. It should show JSON.
4. MicroSIP → **Settings** → **Directory of Users**: `http://localhost:8088/` → Save → restart MicroSIP.

**Number format:** in the DUNDi network (DB0HTV, DB0FS, DB0SDA, CQ0ELX, …) numbers are dialled **without** `00` (e.g. `312200337440`);
on the Austrian HAMSIP system **with** `00` (e.g. `00633220925231`). The script defaults to no `00`.
If you are registered at an Austrian HAMSIP registrar, set `$NumberPrefix = '00'` at the top of the script.

Only if you want to remove it later (not part of the installation): `powershell -ExecutionPolicy Bypass -File C:\HAMNET\install-autostart.ps1 -Remove`

### Adding a member list
If your PBX publishes a page with all its users, add it to `$MemberLists` at the top of the script.
Supported: HTML tables (`<td>Name</td><td>Number</td>`), Snom XML, Grandstream XML. Pull requests are welcome.

### Limitations
- "Online" only means "registered". The script cannot tell whether someone is on a call.
- **Online does not mean reachable.** Whether a call gets through depends on whether your own PBX has a route
  to the callee's PBX. For example, the German DUNDi network and the Austrian HAMSIP system are not reachable
  from every PBX. If you hear "connection not possible" or get "Decline", ask your PBX's sysop.
- Dialling around your own PBX (`number@server`) is no substitute: many PBXs reject it (403), and behind NAT
  there is usually no audio.
- If CQ0ELX briefly loses a PBX, that PBX's users show as offline until it is back.
- The script depends on the source pages' formats. If an operator changes theirs, the script must be updated.

---

73 de HB9VQQ · MIT License
