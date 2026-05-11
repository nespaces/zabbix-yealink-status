# Zabbix Yealink Status

External check scripts for monitoring Yealink SIP account registration status and filling Zabbix host inventory via Yealink Web API.

Repository: `nespaces/zabbix-yealink-status`

This repository intentionally mirrors the target Zabbix path:

```text
usr/lib/zabbix/externalscripts/
```

So the scripts are stored in the same relative path where they should be installed on the Zabbix server.

Tested with:

- Yealink T43U
- Firmware: `108.86.0.70`
- Zabbix: `2.4.6`

## Repository layout

```text
.
├── README.md
├── LICENSE
├── usr/
│   └── lib/
│       └── zabbix/
│           └── externalscripts/
│               ├── yealink_account_status.sh
│               └── yealink_inventory.sh
└── zabbix/
    ├── items.txt
    └── trigger-example.txt
```

## Features

- SIP account registration monitoring
- Zabbix trigger for unregistered SIP account
- Automatic Zabbix host inventory population:
  - model
  - firmware
  - SIP user / extension
  - SIP server
- Uses Yealink web session authentication via `JSESSIONID`
- Does not use HTTP Basic Auth

## How it works

Login:

```text
POST /api/auth/login?p=Login
```

Body:

```text
username=admin&pwd=admin
```

Registration status:

```text
GET /api/account/status?p=AccountRegister
```

Inventory/account info:

```text
GET /api/account/info?p=AccountRegister
GET /api/common/info?p=Status
```

Example Yealink status response:

```json
{
  "ret": "ok",
  "data": {
    "1": "2",
    "2": "0"
  }
}
```

## Status codes

```text
0  = Disabled / Empty account
2  = Registered
97 = Device unavailable / connection error
98 = Login failed
99 = API or parsing error
```

For trigger logic, `2` is OK. Any other value means the SIP account is not registered or the check failed.

## Requirements

On the Zabbix server:

```bash
curl
bash
python3
```

`python` fallback is also supported by the inventory script.

## Installation

Clone the repository:

```bash
git clone https://github.com/nespaces/zabbix-yealink-status.git
cd zabbix-yealink-status
```

Copy scripts to the real Zabbix external scripts directory:

```bash
sudo cp usr/lib/zabbix/externalscripts/*.sh /usr/lib/zabbix/externalscripts/

sudo chmod +x /usr/lib/zabbix/externalscripts/yealink_account_status.sh
sudo chmod +x /usr/lib/zabbix/externalscripts/yealink_inventory.sh

sudo chown zabbix:zabbix /usr/lib/zabbix/externalscripts/yealink_account_status.sh
sudo chown zabbix:zabbix /usr/lib/zabbix/externalscripts/yealink_inventory.sh
```

Or from the repository root:

```bash
sudo install -o zabbix -g zabbix -m 0755 usr/lib/zabbix/externalscripts/yealink_account_status.sh /usr/lib/zabbix/externalscripts/
sudo install -o zabbix -g zabbix -m 0755 usr/lib/zabbix/externalscripts/yealink_inventory.sh /usr/lib/zabbix/externalscripts/
```

## Manual tests

Registration status:

```bash
sudo -u zabbix /usr/lib/zabbix/externalscripts/yealink_account_status.sh <PHONE_IP> admin admin 1
```

Expected result for registered Account 1:

```text
2
```

Inventory:

```bash
sudo -u zabbix /usr/lib/zabbix/externalscripts/yealink_inventory.sh <PHONE_IP> admin admin model 1
sudo -u zabbix /usr/lib/zabbix/externalscripts/yealink_inventory.sh <PHONE_IP> admin admin firmware 1
sudo -u zabbix /usr/lib/zabbix/externalscripts/yealink_inventory.sh <PHONE_IP> admin admin sip_user 1
sudo -u zabbix /usr/lib/zabbix/externalscripts/yealink_inventory.sh <PHONE_IP> admin admin sip_server 1
```

## Zabbix template macros

Add these macros to your Yealink template:

```text
{$YEALINK_USER}       admin
{$YEALINK_PASSWORD}   admin
{$YEALINK_ACCOUNT}    1
```

The host IP is taken automatically from the host interface:

```text
{HOST.IP}
```

## Zabbix item: registration status

Create item in `Template Yealink`:

```text
Name:
Yealink: Account {$YEALINK_ACCOUNT} registration status

Type:
External check

Key:
yealink_account_status.sh["{HOST.IP}","{$YEALINK_USER}","{$YEALINK_PASSWORD}","{$YEALINK_ACCOUNT}"]

Type of information:
Numeric unsigned

Update interval:
60
```

## Zabbix trigger: unregistered account

For Zabbix 2.4.x:

```text
{Template Yealink:yealink_account_status.sh["{HOST.IP}","{$YEALINK_USER}","{$YEALINK_PASSWORD}","{$YEALINK_ACCOUNT}"].last()}<>2
```

Recommended trigger name:

```text
Yealink Account {$YEALINK_ACCOUNT} is not registered
```

## Avoiding false Unregistered alerts

If the phone is unavailable by network, the registration script may return a non-2 value.

Recommended setup:

1. Link the standard ICMP Ping template to the same host.
2. Add dependency to the Yealink Unregistered trigger from the ICMP unavailable trigger.

Result:

```text
Phone unavailable by ICMP
→ only ICMP problem is shown

Phone is available, but SIP account status is not 2
→ Unregistered problem is shown
```

## Zabbix inventory items

Enable automatic inventory on the host:

```text
Configuration → Hosts → Host → Inventory → Automatic
```

Then create these external check items in the Yealink template.

### Model

```text
Name:
Yealink: Model

Type:
External check

Key:
yealink_inventory.sh["{HOST.IP}","{$YEALINK_USER}","{$YEALINK_PASSWORD}","model","{$YEALINK_ACCOUNT}"]

Type of information:
Character

Update interval:
3600

Populates host inventory field:
Type
```

### Firmware

```text
Name:
Yealink: Firmware

Type:
External check

Key:
yealink_inventory.sh["{HOST.IP}","{$YEALINK_USER}","{$YEALINK_PASSWORD}","firmware","{$YEALINK_ACCOUNT}"]

Type of information:
Character

Update interval:
3600

Populates host inventory field:
Software
```

### SIP user

```text
Name:
Yealink: SIP user

Type:
External check

Key:
yealink_inventory.sh["{HOST.IP}","{$YEALINK_USER}","{$YEALINK_PASSWORD}","sip_user","{$YEALINK_ACCOUNT}"]

Type of information:
Character

Update interval:
3600

Populates host inventory field:
Alias
```

### SIP server

```text
Name:
Yealink: SIP server

Type:
External check

Key:
yealink_inventory.sh["{HOST.IP}","{$YEALINK_USER}","{$YEALINK_PASSWORD}","sip_server","{$YEALINK_ACCOUNT}"]

Type of information:
Character

Update interval:
3600

Populates host inventory field:
Notes
```

## Value mapping recommendation

```text
0  = Disabled / Empty
2  = Registered
97 = Device unavailable
98 = Login failed
99 = API / parse error
```

## Notes

- The scripts use `curl -k` because Yealink phones usually use self-signed HTTPS certificates.
- HTTP Basic Auth does not work for these API endpoints.
- Tested on Yealink firmware `<FIRMWARE_VERSION>`.
- Other Yealink models should work if they use the same Web API endpoints.
