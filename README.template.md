# Narrow Gate

Local scaffold for the **Narrow Gate** project.

## Quick Start

### Linux

```bash
git clone https://github.com/your-org/narrowgate.git
cd narrowgate
curl -fsSL https://raw.githubusercontent.com/your-org/narrowgate/main/scripts/install.sh | bash -s -- --yes
```

### Windows

```powershell
git clone https://github.com/your-org/narrowgate.git
cd narrowgate
.\scripts\install.ps1
```

### Docker

```bash
docker compose up --build
```

## Project Structure

```
narrowgate/
├── cmd/narrowgate/          # Main application
├── internal/                # Internal packages
├── packaging/               # Distribution packaging
│   ├── systemd/            # Systemd service files
│   ├── config/             # Default configs
│   └── debian/             # Debian packaging
├── scripts/                # Build/install scripts
├── ui-php/                 # Web UI
├── assets/                 # Static assets
├── docs/                   # Documentation
├── .github/workflows/      # CI/CD pipelines
├── Dockerfile
├── docker-compose.yml
├── Makefile
├── go.mod
└── README.md
```

## Building from Source

### Prerequisites

- Go 1.21+
- Git

### Build

```bash
# All platforms
make build

# Specific platforms
make build-linux-amd64
make build-linux-arm64
make build-windows
```

### Cross-Platform with Go

```bash
GOOS=linux GOARCH=amd64 go build -o narrowgate ./cmd/narrowgate
GOOS=linux GOARCH=arm64 go build -o narrowgate ./cmd/narrowgate
GOOS=windows GOARCH=amd64 go build -o narrowgate.exe ./cmd/narrowgate
```

## Development

```bash
# Run tests
make test

# Format code
make fmt

# Lint code
make lint
```

## CI/CD

GitHub Actions workflows are provided for:

- Linux AMD64/ARM64 builds
- Windows x64 builds
- macOS builds
- Debian package builds
- Docker image builds

See `.github/workflows/` for details.

## Documentation

- [README.md](README.md) - Main documentation
- [CONTRIBUTING.md](CONTRIBUTING.md) - Contribution guidelines
- `docs/` - Additional documentation

## License

MIT License - see [LICENSE](LICENSE) file.
