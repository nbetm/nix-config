# Colima Setup (atlas)

atlas runs Docker and Incus in two Colima VMs.
Nix installs the tools and the Lima override that mounts `/nix/store` into every VM.
The VMs themselves live outside the repo, because Colima rewrites its own config on every start.

## Docker

```bash
colima start
docker run --rm hello-world
```

The default profile uses the `vz` VM type and the Docker runtime.
Colima creates a `colima` Docker context and switches to it.

## Incus

```bash
colima start incus --runtime incus --cpu 4 --memory 12
incus remote list
```

The Incus runtime turns on nested virtualization and a reachable VM address by itself.
Colima also adds `colima-incus` as an Incus remote and makes it the default.
The first start asks for your sudo password.
Colima uses it to write `/etc/sudoers.d/colima`, which lets it add a macOS route to the container network.

## Agent sandboxes

```bash
agent-sandbox-bake
cd ~/projects/<project>
agent-sandbox enter
```

The bake creates the `agent-sandbox` profile from `configs/agent-sandbox/dot-local/share/agent-sandbox/colima-profile.yaml` when the profile is missing.
Inside a box, `$AGENT_SANDBOX_HOST` is `host.lima.internal`, which reaches the Mac.
