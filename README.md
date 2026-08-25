# Nvidia Openshell Install

Start or restart the local gateway with:
  brew services restart openshell

Register it with the OpenShell CLI:
  openshell gateway add https://localhost:17670 --local --name openshell

## For systemd service
To start nvidia/openshell/openshell now and restart at login:
  brew services start nvidia/openshell/openshell

## For one time start:
Or, if you don't want/need a background service you can just run:
  /opt/homebrew/opt/openshell/libexec/openshell-gateway-homebrew-service
openshell: restarting OpenShell Homebrew service...

On Success: 

==> Successfully started `openshell` (label: homebrew.mxcl.openshell)
openshell: registering local gateway as jayce...
✓ Gateway 'openshell' added and set as active
  Endpoint: https://localhost:17670
  Type: local
✓ TLS certificates present
