# flutter-ios-intercept

A lightweight helper script to intercept HTTP/HTTPS traffic from Flutter iOS applications using macOS USB Internet Sharing and Burp Suite.

## Overview

`flutter-ios-intercept` simplifies the process of routing iPhone traffic through macOS and transparently redirecting it to a local proxy.

This approach is particularly useful for Flutter applications, where traditional proxy configuration may not be respected due to the use of dart:io.

Instead of relying on VPN-based solutions, this tool leverages:

- macOS Internet Sharing (USB)
- `pf` (Packet Filter) for traffic redirection
- Burp Suite as the interception proxy

No manual proxy configuration is required on the iPhone.

### Features
- Transparent traffic interception via USB
- No proxy configuration needed on iOS
- Simple on/off toggle script
- Designed for Flutter networking behavior
- Works with Burp Suite (port configurable)

### Requirements
- macOS with administrative privileges
- iPhone (connected via USB)
- Burp Suite
- `pf` (built-in macOS firewall)

### How It Works
- iPhone connects to macOS via USB
- Internet Sharing routes traffic through macOS
- `pf` redirects traffic to Burp Suite
- Burp intercepts HTTP/HTTPS requests

### Usage

Clone the repository

```
git clone https://github.com/n3k00n3/flutter-ios-intercept.git
cd flutter-ios-intercept
```

Enable interception

```
chmod +x proxy_toggle.sh
./proxy_toggle.sh on
```

Disable interception

```
./proxy_toggle.sh off
```

### Burp Suite Setup
- Open Burp Suite
- Go to Proxy > Options
- Add a listener:
- Bind address: 0.0.0.0
- Port: 8889
- Support invisible proxying

### Notes
- Internet Sharing must be enabled manually on macOS
- No proxy setup is required on the iPhone
- Works best on development builds
- Apps with certificate pinning may block interception
