# Classical Cipher Suite (8086 Assembly)

A menu-driven encryption and decryption tool written in 8086 Assembly Language for **EMU8086**, using DOS interrupts (`INT 21h`).

## Features
- **Main Menu:**
  1. Encryption (Caesar, Atbash, Vigenere)
  2. Decryption (Caesar, Atbash, Vigenere)
  3. Auto Decryption (Caesar Cipher only: tries keys 1-25)
  4. Exit
- **Case & Character Handling:** Preserves uppercase (`A-Z`) and lowercase (`a-z`) letters; leaves spaces, digits, and symbols unchanged.
- **Manual Keys:**
  - **Caesar:** Shift key `1-25` (plus 25-key brute-force scoring in Auto Decryption).
  - **Atbash:** Symmetric reverse-alphabet mapping (no key required).
  - **Vigenere:** Letter keyword (case-insensitive; skips non-letters).

## How to Run (EMU8086)
1. Open `MultiCipher.asm` in EMU8086.
2. Click **Compile** and then **Run**.
3. Follow the on-screen prompts (max 60 characters per message).

## Repository Files
- `MultiCipher.asm` - Complete 8086 Assembly source code
- `README.md` - Project documentation
