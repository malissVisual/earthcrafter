# Dig & Build (Roblox, place TEST)

Hra na společné kopání a stavění. Texty ve hře jsou anglicky.

**Hlavní verze hry je v Roblox Studiu (Team Create).** Tohle repo je záloha a přehled kódu, samo se se Studiem nesynchronizuje.

- `skripty/` – všechny skripty ze Studia, složky odpovídají stromu ve Studiu
- `skripty/ServerScriptService/README_FOR_CLAUDE.luau` – jak hra funguje, přečíst jako první
- `mapa/` – celá hra jako soubor `.rbxl` (lobby, terén, modely, skripty)
- ostatní složky – modely z Blenderu, textury, ikony a skripty, které je vyrábějí

Přípony: `.server.luau` = Script, `.client.luau` = LocalScript, `.luau` = ModuleScript. `init` = skript, který má v sobě další skripty. `.meta.json` s `Enabled: false` = skript je ve Studiu vypnutý.
Skripty odložené v ServerStorage jsou jen v souboru mapy.
