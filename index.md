---
layout: default
title: ""
---
# Trustee Application

The Trustee Application is used by election trustees to participate in the key ceremony, perform partial decryptions, and verify election results.

{% assign releases = site.data.trustee_app %}
{% assign latest = releases.first %}
## Latest release — v{{ latest.version }}

| Platform | Download |
|----------|----------|
| Windows  | {% if latest.windows %}[Trustee Application {{ latest.version }} (exe)]({{ latest.windows }}){% else %}Not available for this version{% endif %} |
| macOS    | {% if latest.macos %}[Trustee Application {{ latest.version }} (dmg)]({{ latest.macos }}){% else %}Not available for this version{% endif %} |

## Older versions

| Version | Windows | macOS | Linux |
|---------|---------|-------|-------|
{% for release in releases offset:1 %}| v{{ release.version }} | {% if release.windows %}[exe]({{ release.windows }}){% else %}N/A{% endif %} | {% if release.macos %}[dmg]({{ release.macos }}){% else %}N/A{% endif %} | {% if release.linux %}[{{ release.linux | split: "." | last }}]({{ release.linux }}){% else %}N/A{% endif %} |
{% endfor %}

---

# Keys Application

Generate and manage cryptographic key pairs used in the voting process.

## Latest release - v1.2.0

| Platform | Download                                                                    |
|----------|-----------------------------------------------------------------------------|
| Windows  | [Assembly Voting Keys 1.2.0 (exe)](keys-app/Assembly.Voting.Keys.1.2.0.exe) |
| macOS    | [Assembly Voting Keys 1.2.0 (dmg)](keys-app/Assembly.Voting.Keys-1.2.0.dmg) |
