# Augury

A personal Warhammer 40,000 (11th edition) companion app for iPhone Duo and iPad.
It shows exactly what each unit rolls, based on its real wargear and the models
still alive.

Spec: https://claude.ai/artifact/7Y3vM1ka8mSFmA4jCjbCkW

Rules data powered by [Wahapedia](https://wahapedia.ru). Personal use only.

## Layout

```
Augury/
├── AuguryKit/          Swift package: everything that isn't UI
│   ├── Sources/AuguryKit/
│   │   ├── Roster/     list import (official app + New Recruit text exports)
│   │   ├── Matching/   name normalization for matching lists to rules data
│   │   ├── Rules/      Augury's rules types, RulesDataProvider protocol,
│   │   │               RulesLibrary (refresh + on-device cache)
│   │   └── Providers/  data sources; Wahapedia is the only one so far
│   └── Tests/AuguryKitTests/
│       └── Fixtures/   real exports used as parser test cases
├── Augury/             the iOS app (Xcode project, created in Xcode)
└── docs/               notes, including the Wahapedia CSV layout
```

AuguryKit has no UI code, so all parsing and data logic can be tested
from the terminal with `swift test`.

## First-time setup

1. **Create the app project in Xcode.** File > New > Project > iOS > App.
   - Product Name: `Augury`
   - Organization Identifier: `com.kptristan`
   - Interface: SwiftUI · Storage: None
   - Save it **inside** `~/repos/Augury`. Xcode makes an `Augury/` folder there
     holding `Augury.xcodeproj`.
   - Untick "Create Git repository on my Mac". The repo lives at `~/repos/Augury`.
2. **Link AuguryKit to the app.** In the project: File > Add Package Dependencies… >
   Add Local… > pick `~/repos/Augury/AuguryKit` > add the `AuguryKit` library to
   the `Augury` target.
3. **Run the tests.**
   ```sh
   cd ~/repos/Augury/AuguryKit && swift test
   ```
4. **Put it on GitHub.** Create a private repo named `Augury` on GitHub, then:
   ```sh
   cd ~/repos/Augury
   git init -b main
   git add .
   git commit -m "Set up Augury: AuguryKit list importers, tests, spec notes"
   git remote add origin git@github.com:tfhari/Augury.git
   git push -u origin main
   ```

After that, work on feature branches with pull requests, as in Tome.
