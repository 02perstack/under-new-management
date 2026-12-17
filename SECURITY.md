# Security policy

Under New Management: A Matter of Process is a development preview. No packaged release has been published, so no version is formally supported. Reports against `main` are welcome.

## Report a problem privately

Use GitHub's private reporting: open the repository's **Security** tab and choose **Report a vulnerability**. This creates a private security advisory that only you and the maintainers can see. Please do not post details in a public issue or pull request.

If the **Report a vulnerability** button is not shown, private reporting has not been switched on. In that case open a public issue that says only "I have a security report and need a private way to send it". Do not include details. The maintainer will arrange a private route.

This project has no security mailbox and no paid bounty. Reports are handled by one volunteer maintainer, so answers may take days. Nothing here is a promise of a fix date.

## What is in scope

- **Class market host** (`game/market_host.gd`, `game/sim/market_session.gd`): the instructor's local web server. It speaks plain HTTP, uses join codes as its only authority and has no accounts. Reports of anything that goes beyond what [CLASSROOM.md](docs/CLASSROOM.md) already says it exposes are in scope: reading files on the host, running code, bypassing the 8 KB request limit, acting as another team without its code, or stopping the host with a small request.
- **Class save host** (`game/save_host.gd`, `game/sim/save_store.gd`): the same server code with a 2 MiB body limit, holding learner codes and saves. In scope beyond what [SELF_HOSTING.md](docs/SELF_HOSTING.md) says it exposes: reading or replacing another learner's save, using a revoked code, storing a save the game would refuse, or reading files on the host.
- **Saves and imports:** loading a crafted save, scenario, workshop file, translation pack or portable save that crashes the game, escapes the user data folder or runs code. The game rejects invalid saves (`game/sim/save_validation.gd`); a way around that is in scope.
- **SCORM package** (`harness/scorm.py`, `harness/scorm_bridge.js`): the package and its script. Score forgery in the learner's browser is a known limit, not a vulnerability.
- **Web build and release packages:** anything that makes a packaged file differ from the source it was built from.
- **Repository and build tooling:** secrets in the repository, unsafe workflow permissions, supply-chain problems in `harness/` or `.github/`.

## What is out of scope

- Attacks that need a network you do not trust: the class market is plain HTTP by design and is documented as unsafe on public networks.
- Game balance, wrong simulation results or learning content errors. Report those as ordinary [issues](https://github.com/02perstack/under-new-management/issues/new/choose).
- Findings in Godot itself. Report those to the [Godot project](https://godotengine.org/).
- Reports from automated scanners without a working example.

## What to include

The build version (a saved problem report records it), the platform, what you did, what you expected and what happened. A small file that shows the problem helps. Do not send real personal data.
