# Classical Cipher Suite (8086 Assembly)

A simple menu-based encryption and decryption tool written in **8086 Assembly Language** for **EMU8086**. It uses DOS interrupts (`INT 21h`) to implement three classical ciphers along with automatic brute-force decryption for the Caesar Cipher.

---

## Features

* **Main Menu Interface:**
  1. **Encryption** (Caesar, Atbash, Vigenère)
  2. **Decryption** (Caesar, Atbash, Vigenère)
  3. **Auto Decryption** (Caesar Cipher only — tries all 25 keys)
  4. **Exit**
* **Case Preservation:** Keeps uppercase (`A-Z`) and lowercase (`a-z`) letters as they are.
* **Special Characters:** Spaces, numbers, and symbols remain unchanged.
* **Manual Key Input:**
  * **Caesar Cipher:** User enters a shift key between `1` and `25` for both encryption and decryption.
  * **Atbash Cipher:** Uses fixed reverse alphabet mapping (`A ↔ Z`, `a ↔ z`), so no key is required.
  * **Vigenère Cipher:** User enters an alphabetic keyword (case-insensitive) for both encryption and decryption.
* **Saved Ciphertext:** Option to press `Enter` during decryption to reuse the last encrypted message.
* **Input Validation:** Handles empty inputs, invalid menu choices, invalid Caesar keys, and non-alphabetic Vigenère keywords.

---

## How to Run in EMU8086

1. Download and open **EMU8086**.
2. Load the `.asm` source file (e.g., `v3.asm` or `Project.asm`).
3. Click **Emulate** (or **Compile** and then **Run**).
4. Follow the on-screen menu prompts.

---

## Example Usage

### 1. Caesar Cipher

* **Input:** `Hello, 123!`
* **Key:** `3`
* **Encrypted:** `Khoor, 123!`
* **Decrypted:** `Hello, 123!`

### 2. Atbash Cipher

* **Input:** `Hello 123!`
* **Encrypted:** `Svool 123!`
* **Decrypted:** `Hello 123!`

### 3. Vigenère Cipher

* **Input:** `Attack 2026!`
* **Keyword:** `LEMON` (or `lemon`)
* **Behavior:** Only letters shift; spaces, numbers, and symbols stay unchanged.

### 4. Auto Decryption (Caesar Only)

* Select option `3` from the main menu.
* Enter a Caesar-encrypted message (or press `Enter` for the last saved one).
* The program tests all 25 shift keys (`1–25`), scores each result using English letter frequency and common letter pairs, and shows the best guess.

---

## Limitations

* Maximum input length is **60 characters**.
* Auto Decryption works only for the **Caesar Cipher**.
* Designed specifically for **16-bit 8086 / EMU8086** environments.

---

## License

This project is open source and free to use for educational purposes.