# Free Public Demo Server (Cloudflare Tunnel)

The DB Bank Flask application and MySQL database remain on the presentation laptop. Cloudflare Tunnel gives the Flask application a public HTTPS address, so the website and Android app can use it from any Wi-Fi network while the laptop remains on.

## Start the public server

Open PowerShell in the project folder and run:

```powershell
Set-ExecutionPolicy -Scope Process Bypass
.\start_public_server.ps1
```

The first run downloads Cloudflare's official tunnel program to the current Windows user's local application-data folder. The script starts the Flask server when needed and prints a URL similar to `https://orange-example.trycloudflare.com`.

Keep the PowerShell window open during the demo. Open the printed URL on another phone or laptop to verify it works.

## Important limitation of the free Quick Tunnel

The public URL changes when the tunnel is stopped. This avoids changing the address when switching Wi-Fi during one running demo, but a newly generated URL must be placed in the Android app's `API_BASE_URL` before building a new APK.

For a permanent URL, log in to Cloudflare with a free account, add a domain, and create a named tunnel. The Flask/MySQL project itself does not need to be moved or changed.
