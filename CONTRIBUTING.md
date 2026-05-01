# Contributing to Narrow Gate

Thank you for your interest in contributing to Narrow Gate!

> **Note:** Narrow Gate is a fork of [Pi-hole](https://github.com/pi-hole/pi-hole). We gratefully accept contributions that improve Narrow Gate while maintaining compatibility with the upstream Pi-hole project.

## Getting Started

1. **Fork the repository** on GitHub
2. **Clone your fork** locally:
   ```bash
   git clone https://github.com/your-username/narrowgate.git
   cd narrowgate
   ```
3. **Add upstream remote** (Pi-hole):
   ```bash
   git remote add pi-hole https://github.com/pi-hole/pi-hole.git
   ```

## Development Setup

### Prerequisites

- Go 1.21+
- Git
- CMake (for Linux builds)
- GCC (for Linux builds)

### Quick Start

```bash
# Install dependencies
make deps

# Build the project
make build

# Run tests
make test

# Format code
make fmt
```

## Branching Strategy

- `main` - Stable release branch
- `develop` - Development branch (default for PRs)
- `feature/*` - New features
- `fix/*` - Bug fixes
- `docs/*` - Documentation updates

## Making Changes

1. **Create a feature branch**:
   ```bash
   git checkout -b feature/your-feature-name
   ```

2. **Make your changes**:
   - Follow the existing code style
   - Add tests for new functionality
   - Update documentation as needed

3. **Commit your changes**:
   ```bash
   git add .
   git commit -m "feat: add new feature description"
   ```

   Follow [Conventional Commits](https://www.conventionalcommits.org/):
   - `feat:` New feature
   - `fix:` Bug fix
   - `docs:` Documentation changes
   - `style:` Code style changes
   - `refactor:` Code refactoring
   - `test:` Test changes
   - `chore:` Build/tooling changes

4. **Push to your fork**:
   ```bash
   git push origin feature/your-feature-name
   ```

5. **Open a Pull Request** on GitHub

## Code Standards

### Go Code

- Run `go fmt ./...` before committing
- Run `go vet ./...` to check for issues
- Add doc comments for exported functions
- Handle errors explicitly
- Use constant-time comparison for sensitive data

### Shell Scripts

- Use `set -euo pipefail`
- Check for required commands
- Provide usage/help functions
- Support both interactive and non-interactive modes

### Documentation

- Update README.md for user-facing changes
- Add code comments for complex logic
- Update configuration comments in config files

## Testing

### Unit Tests

```bash
go test -v ./...
```

### Test Coverage

```bash
make test-coverage
```

### Integration Tests

Run Docker integration tests:

```bash
docker compose up --build
docker compose exec narrowgate go test ./...
```

## Reporting Issues

When reporting issues, please include:

- Go version (`go version`)
- Operating system and version
- Steps to reproduce the issue
- Expected vs actual behavior
- Relevant log output

## Security

If you discover a security vulnerability, please:

1. **DO NOT** open a public issue
2. Email: narrowgate@example.com (replace with actual security contact)
3. Wait for acknowledgment before disclosing

## License

By contributing, you agree that your contributions will be licensed under the MIT License.
