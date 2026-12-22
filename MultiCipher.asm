; Multi-Cipher Tool (8086, EMU8086)
; Main Menu:
;   1 = Encryption (Caesar, Atbash, Vigenere)
;   2 = Decryption (Caesar, Atbash, Vigenere)
;   3 = Auto Decryption (Caesar Cipher only: tries keys 1..25)
;   4 = Exit

.model small
.stack 100h

.data
CR      equ 13
LF      equ 10
NPAIRS  equ 25

CIPHER_CAESAR   equ 1
CIPHER_ATBASH   equ 2
CIPHER_VIGENERE equ 3

; Saved state for last encrypted message
cipherType  db 0
key         db 0
msglen      db 0
hasData     db 0

vigKey      db 61 dup(0)
vigLen      db 0
hasVigKey   db 0

inbuf       db 61, 0, 62 dup(0)
decbuf      db 61, 0, 62 dup(0)
keybuf      db 61, 0, 62 dup(0)
numbuf      db 5, 0, 6 dup(0)
cipher      db 64 dup(0)
decrypted   db 64 dup(0)

; Working buffers for active decryption
activeSrcPtr    dw 0
activeSrcLen    db 0
activeKey       db 0
activeVigBuf    db 61 dup(0)
activeVigLen    db 0

; Used by auto decrypt (Caesar only)
crackbuf    db 61, 0, 62 dup(0)
trial       db 64 dup(0)
srcPtr      dw 0
srcLen      db 0
tryKey      db 0
bestKey     db 0
bestScore   dw 0

; How common each letter is in English (A to Z)
freq        db 8,1,3,4,13,2,2,6,7,0,1,4,2
            db 7,8,2,0,6,6,9,3,1,2,0,2,0
; 25 common letter pairs: TH HE IN ER AN ...
pairs       db 'THHEINERANREONATENND'
            db 'TIESORTEOFEDISITALAR'
            db 'STTONTLLOU'

txtTitle    db CR,LF,'=== CLASSICAL CIPHER SUITE (8086) ===',CR,LF,'$'
txtMenu     db CR,LF
            db '1. Encryption',CR,LF
            db '2. Decryption',CR,LF
            db '3. Auto Decryption (Caesar Cipher only)',CR,LF
            db '4. Exit',CR,LF
            db 'Choose (1-4): $'
txtCipher   db CR,LF
            db 'Select Cipher:',CR,LF
            db '1. Caesar Cipher',CR,LF
            db '2. Atbash Cipher',CR,LF
            db '3. Vigenere Cipher',CR,LF
            db 'Choose (1-3): $'
txtAsk      db CR,LF,'Enter your message (max 60 characters): $'
txtAskDec   db CR,LF,'Enter encrypted text (or press Enter for the last one): $'
txtAskC     db CR,LF,'Enter cipher text (or press Enter for the last one): $'
txtAskCKey  db CR,LF,'Enter Caesar shift key (1-25): $'
txtBadCKey  db CR,LF,'Error: enter a valid number between 1 and 25.',CR,LF,'$'
txtAskKey   db CR,LF,'Enter Vigenere keyword (letters only, max 60): $'
txtEmpty    db CR,LF,'Error: nothing was entered.',CR,LF,'$'
txtBadKey   db CR,LF,'Error: keyword must contain at least one letter (A-Z).',CR,LF,'$'
txtNoData   db CR,LF,'Nothing to decrypt yet. Encrypt a message first.',CR,LF,'$'
txtNoLet    db CR,LF,'No letters found, so no guess is possible.',CR,LF,'$'
txtMore     db CR,LF,'-- press any key for more --$'
txtNote     db CR,LF,'(If this looks wrong, check the list above.)',CR,LF,'$'
txtBad      db CR,LF,'Invalid choice. Please try again.',CR,LF,'$'
txtBye      db CR,LF,'Goodbye!',CR,LF,'$'
txtCrLf     db CR,LF,'$'

lblCipher   db CR,LF,'Cipher            : $'
lblCaesar   db 'Caesar Cipher$'
lblAtbash   db 'Atbash Cipher$'
lblVig      db 'Vigenere Cipher$'
lblOrig     db CR,LF,'Original message  : $'
lblKey      db CR,LF,'Key (shift)       : $'
lblVigKey   db CR,LF,'Keyword           : $'
lblEnc      db CR,LF,'Encrypted message : $'
lblDec      db CR,LF,'Decrypted message : $'
lblTry      db CR,LF,'Key $'
lblColon    db ' : $'
lblBest     db CR,LF,CR,LF,'Best guess key    : $'

.code

main proc
    mov ax, @data
    mov ds, ax
    mov es, ax

    lea dx, txtTitle
    call PrintString

MainMenu:
    lea dx, txtMenu
    call PrintString
    mov ah, 01h
    int 21h
    push ax
    lea dx, txtCrLf
    call PrintString
    pop ax

    cmp al, '1'
    je  Opt1
    cmp al, '2'
    je  Opt2
    cmp al, '3'
    je  Opt3
    cmp al, '4'
    je  Opt4

    lea dx, txtBad
    call PrintString
    jmp MainMenu

Opt1:
    call Encrypt
    jmp MainMenu

Opt2:
    call Decrypt
    jmp MainMenu

Opt3:
    call AutoCrack
    jmp MainMenu

Opt4:
    lea dx, txtBye
    call PrintString
    mov ax, 4C00h
    int 21h
main endp

; DX = $-terminated string
PrintString proc
    push ax
    mov ah, 09h
    int 21h
    pop ax
    ret
PrintString endp

; Prints CX characters starting at SI
PrintChars proc
    push ax
    push cx
    push dx
    push si
    jcxz PC_Done
PC_Loop:
    mov dl, [si]
    mov ah, 02h
    int 21h
    inc si
    loop PC_Loop
PC_Done:
    pop si
    pop dx
    pop cx
    pop ax
    ret
PrintChars endp

; Prints unsigned number in AL (0-255)
PrintNumber proc
    push ax
    push bx
    push cx
    push dx
    mov ah, 0
    mov bx, 10
    mov cx, 0
PN_Divide:
    xor dx, dx
    div bx
    push dx
    inc cx
    cmp ax, 0
    jne PN_Divide
PN_Print:
    pop dx
    add dl, '0'
    mov ah, 02h
    int 21h
    loop PN_Print
    pop dx
    pop cx
    pop bx
    pop ax
    ret
PrintNumber endp

; Prints cipher name for code in AL (1..3)
PrintCipherName proc
    push ax
    push dx
    lea dx, lblCipher
    call PrintString
    cmp al, CIPHER_CAESAR
    je  PCN_Caesar
    cmp al, CIPHER_ATBASH
    je  PCN_Atbash
    lea dx, lblVig
    jmp PCN_Out
PCN_Caesar:
    lea dx, lblCaesar
    jmp PCN_Out
PCN_Atbash:
    lea dx, lblAtbash
PCN_Out:
    call PrintString
    pop dx
    pop ax
    ret
PrintCipherName endp

; Displays 1..3 cipher menu; returns choice in AL (1, 2, or 3)
SelectCipher proc
    push dx
SC_Menu:
    lea dx, txtCipher
    call PrintString
    mov ah, 01h
    int 21h
    push ax
    lea dx, txtCrLf
    call PrintString
    pop ax

    cmp al, '1'
    jb  SC_Invalid
    cmp al, '3'
    ja  SC_Invalid
    sub al, '0'
    pop dx
    ret

SC_Invalid:
    lea dx, txtBad
    call PrintString
    jmp SC_Menu
SelectCipher endp

; Converts lowercase letter in AL to uppercase
ToUpper proc
    cmp al, 'a'
    jb  TU_Done
    cmp al, 'z'
    ja  TU_Done
    sub al, 32
TU_Done:
    ret
ToUpper endp

; Shifts letter in AL by BL (0..25). Non-letters stay unchanged.
ShiftLetter proc
    push cx
    cmp al, 'A'
    jb  SL_Done
    cmp al, 'Z'
    jbe SL_Upper
    cmp al, 'a'
    jb  SL_Done
    cmp al, 'z'
    jbe SL_Lower
    jmp SL_Done
SL_Upper:
    mov cl, 'A'
    jmp SL_Shift
SL_Lower:
    mov cl, 'a'
SL_Shift:
    sub al, cl
    add al, bl
    cmp al, 26
    jb  SL_NoWrap
    sub al, 26
SL_NoWrap:
    add al, cl
SL_Done:
    pop cx
    ret
ShiftLetter endp

; SI = src, DI = dst, CX = len, BL = shift (0..25)
CaesarRun proc
    push ax
    push cx
    push si
    push di
    jcxz CR_Done
CR_Loop:
    mov al, [si]
    call ShiftLetter
    mov [di], al
    inc si
    inc di
    loop CR_Loop
CR_Done:
    pop di
    pop si
    pop cx
    pop ax
    ret
CaesarRun endp

; Maps a single letter in AL using Atbash; other chars unchanged
AtbashLetter proc
    cmp al, 'A'
    jb  AL_Done
    cmp al, 'Z'
    jbe AL_Upper
    cmp al, 'a'
    jb  AL_Done
    cmp al, 'z'
    jbe AL_Lower
    jmp AL_Done
AL_Upper:
    mov ah, 'Z'
    sub ah, al
    add ah, 'A'
    mov al, ah
    jmp AL_Done
AL_Lower:
    mov ah, 'z'
    sub ah, al
    add ah, 'a'
    mov al, ah
AL_Done:
    ret
AtbashLetter endp

; SI = src, DI = dst, CX = len
AtbashRun proc
    push ax
    push cx
    push si
    push di
    jcxz AR_Done
AR_Loop:
    mov al, [si]
    call AtbashLetter
    mov [di], al
    inc si
    inc di
    loop AR_Loop
AR_Done:
    pop di
    pop si
    pop cx
    pop ax
    ret
AtbashRun endp

; Reads a Caesar shift key (1..25) from the user.
; Returns AL = key (1..25) on success, or AL = 0 if invalid.
ReadCaesarKey proc
    push bx
    push cx
    push dx
    push si

    lea dx, txtAskCKey
    call PrintString
    lea dx, numbuf
    mov ah, 0Ah
    int 21h

    lea si, numbuf
    mov cl, [si+1]
    mov ch, 0
    cmp cl, 0
    je  RCK_Bad

    add si, 2
    xor ax, ax              ; AX = parsed value
    mov bx, 10
RCK_Loop:
    mov dl, [si]
    cmp dl, '0'
    jb  RCK_Bad
    cmp dl, '9'
    ja  RCK_Bad
    sub dl, '0'
    mov dh, 0
    push dx
    mul bx                  ; AX = AX * 10
    pop dx
    add ax, dx
    cmp ax, 25
    ja  RCK_Bad
    inc si
    loop RCK_Loop

    cmp ax, 1
    jb  RCK_Bad
    jmp RCK_Done

RCK_Bad:
    xor ax, ax
RCK_Done:
    pop si
    pop dx
    pop cx
    pop bx
    ret
ReadCaesarKey endp

; Reads and sanitizes a Vigenere keyword into DS:DI; returns length in AL (0 if invalid)
ReadVigenereKey proc
    push bx
    push cx
    push dx
    push si
    push di

    lea dx, keybuf
    mov ah, 0Ah
    int 21h

    lea si, keybuf
    mov cl, [si+1]
    mov ch, 0
    cmp cl, 0
    je  RVK_Empty

    add si, 2
    xor bx, bx              ; BX = valid letter count
RVK_Loop:
    mov al, [si]
    call ToUpper
    cmp al, 'A'
    jb  RVK_Skip
    cmp al, 'Z'
    ja  RVK_Skip
    sub al, 'A'             ; store shift 0..25
    mov [di+bx], al
    inc bx
RVK_Skip:
    inc si
    loop RVK_Loop

    mov ax, bx
    jmp RVK_Done

RVK_Empty:
    xor ax, ax
RVK_Done:
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    ret
ReadVigenereKey endp

; SI = src, DI = dst, CX = msgLen, BX = keyPtr, DX = keyLen, AL = 0 (encrypt) or 1 (decrypt)
VigenereRun proc
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    push bp

    jcxz VR_Done
    mov bp, dx              ; BP = keyLen
    xor dx, dx              ; DX = key index (0..keyLen-1)
    mov ah, al              ; AH = mode (0=enc, 1=dec)

VR_Loop:
    mov al, [si]
    call IsLetter
    cmp al, 0
    je  VR_CopyRaw

    ; Fetch shift from [BX + DX].
    ; Save BX because BL is used temporarily for the shift value.
    push bx
    push si
    mov si, bx
    add si, dx
    mov bl, [si]            ; BL = shift 0..25
    pop si

    mov al, [si]
    cmp ah, 0
    je  VR_EncChar

    ; Decrypt: shift = (26 - bl) mod 26
    mov bh, 26
    sub bh, bl
    mov bl, bh
    call ShiftLetter
    jmp VR_RestoreBX

VR_EncChar:
    call ShiftLetter

VR_RestoreBX:
    pop bx

VR_Store:
    mov [di], al
    inc dx
    cmp dx, bp
    jb  VR_Next
    xor dx, dx
    jmp VR_Next

VR_CopyRaw:
    mov al, [si]
    mov [di], al

VR_Next:
    inc si
    inc di
    loop VR_Loop

VR_Done:
    pop bp
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret
VigenereRun endp

; Returns AL = 1 if AL is A-Z or a-z, else 0
IsLetter proc
    cmp al, 'A'
    jb  IL_No
    cmp al, 'Z'
    jbe IL_Yes
    cmp al, 'a'
    jb  IL_No
    cmp al, 'z'
    jbe IL_Yes
IL_No:
    mov al, 0
    ret
IL_Yes:
    mov al, 1
    ret
IsLetter endp

Encrypt proc
    call SelectCipher       ; AL = 1, 2, or 3
    push ax

    lea dx, txtAsk
    call PrintString
    lea dx, inbuf
    mov ah, 0Ah
    int 21h

    lea si, inbuf
    mov cl, [si+1]
    mov ch, 0
    cmp cl, 0
    jne EN_HaveMsg

    pop ax
    lea dx, txtEmpty
    call PrintString
    ret

EN_HaveMsg:
    pop ax
    mov cipherType, al
    mov msglen, cl

    cmp al, CIPHER_CAESAR
    je  EN_Caesar
    cmp al, CIPHER_ATBASH
    je  EN_Atbash
    jmp EN_Vigenere

EN_Caesar:
    call ReadCaesarKey
    cmp al, 0
    jne EN_CaesarOk
    lea dx, txtBadCKey
    call PrintString
    ret

EN_CaesarOk:
    mov key, al
    lea si, inbuf
    add si, 2
    lea di, cipher
    mov cl, msglen
    mov ch, 0
    mov bl, key
    call CaesarRun
    jmp EN_Display

EN_Atbash:
    lea si, inbuf
    add si, 2
    lea di, cipher
    mov cl, msglen
    mov ch, 0
    call AtbashRun
    jmp EN_Display

EN_Vigenere:
    lea dx, txtAskKey
    call PrintString
    lea di, vigKey
    call ReadVigenereKey
    cmp al, 0
    jne EN_VigOk
    lea dx, txtBadKey
    call PrintString
    ret

EN_VigOk:
    mov vigLen, al
    mov hasVigKey, 1

    lea si, inbuf
    add si, 2
    lea di, cipher
    mov cl, msglen
    mov ch, 0
    lea bx, vigKey
    mov dx, 0
    mov dl, vigLen
    mov al, 0               ; encrypt
    call VigenereRun

EN_Display:
    mov al, cipherType
    call PrintCipherName

    lea dx, lblOrig
    call PrintString
    lea si, inbuf
    add si, 2
    mov cl, msglen
    mov ch, 0
    call PrintChars

    cmp cipherType, CIPHER_CAESAR
    jne EN_CheckVigLbl
    lea dx, lblKey
    call PrintString
    mov al, key
    call PrintNumber
    jmp EN_ShowEnc

EN_CheckVigLbl:
    cmp cipherType, CIPHER_VIGENERE
    jne EN_ShowEnc
    lea dx, lblVigKey
    call PrintString
    lea si, keybuf
    add si, 2
    mov cl, keybuf+1
    mov ch, 0
    call PrintChars

EN_ShowEnc:
    lea dx, lblEnc
    call PrintString
    lea si, cipher
    mov cl, msglen
    mov ch, 0
    call PrintChars

    lea dx, txtCrLf
    call PrintString
    mov hasData, 1
    ret
Encrypt endp

Decrypt proc
    call SelectCipher       ; AL = 1, 2, or 3
    push ax

    lea dx, txtAskDec
    call PrintString
    lea dx, decbuf
    mov ah, 0Ah
    int 21h

    lea si, decbuf
    mov cl, [si+1]
    mov ch, 0
    cmp cl, 0
    jne DE_Typed

    cmp hasData, 0
    jne DE_UseSaved
    pop ax
    lea dx, txtNoData
    call PrintString
    ret

DE_UseSaved:
    lea si, cipher
    mov cl, msglen
    jmp DE_GotSrc

DE_Typed:
    add si, 2

DE_GotSrc:
    mov activeSrcPtr, si
    mov activeSrcLen, cl
    pop ax                  ; AL = selected cipher

    cmp al, CIPHER_CAESAR
    je  DE_Caesar
    cmp al, CIPHER_ATBASH
    je  DE_Atbash
    jmp DE_Vigenere

DE_Caesar:
    call ReadCaesarKey
    cmp al, 0
    jne DE_CaesarOk
    lea dx, txtBadCKey
    call PrintString
    ret

DE_CaesarOk:
    mov activeKey, al
    mov si, activeSrcPtr
    lea di, decrypted
    mov cl, activeSrcLen
    mov ch, 0
    mov bl, 26
    sub bl, activeKey
    call CaesarRun

    mov al, CIPHER_CAESAR
    call PrintCipherName

    lea dx, lblEnc
    call PrintString
    mov si, activeSrcPtr
    mov cl, activeSrcLen
    mov ch, 0
    call PrintChars

    lea dx, lblKey
    call PrintString
    mov al, activeKey
    call PrintNumber
    jmp DE_ShowDec

DE_Atbash:
    mov si, activeSrcPtr
    lea di, decrypted
    mov cl, activeSrcLen
    mov ch, 0
    call AtbashRun

    mov al, CIPHER_ATBASH
    call PrintCipherName

    lea dx, lblEnc
    call PrintString
    mov si, activeSrcPtr
    mov cl, activeSrcLen
    mov ch, 0
    call PrintChars
    jmp DE_ShowDec

DE_Vigenere:
    lea dx, txtAskKey
    call PrintString
    lea di, activeVigBuf
    call ReadVigenereKey
    cmp al, 0
    jne DE_VigOk
    lea dx, txtBadKey
    call PrintString
    ret

DE_VigOk:
    mov activeVigLen, al
    mov si, activeSrcPtr
    lea di, decrypted
    mov cl, activeSrcLen
    mov ch, 0
    lea bx, activeVigBuf
    xor dx, dx
    mov dl, activeVigLen
    mov al, 1               ; decrypt
    call VigenereRun

    mov al, CIPHER_VIGENERE
    call PrintCipherName

    lea dx, lblEnc
    call PrintString
    mov si, activeSrcPtr
    mov cl, activeSrcLen
    mov ch, 0
    call PrintChars

    lea dx, lblVigKey
    call PrintString
    lea si, activeVigBuf
    mov cl, activeVigLen
    mov ch, 0
    push ax
    push dx
DE_PrintVigShifts:
    mov dl, [si]
    add dl, 'A'
    mov ah, 02h
    int 21h
    inc si
    loop DE_PrintVigShifts
    pop dx
    pop ax

DE_ShowDec:
    lea dx, lblDec
    call PrintString
    lea si, decrypted
    mov cl, activeSrcLen
    mov ch, 0
    call PrintChars

    lea dx, txtCrLf
    call PrintString
    ret
Decrypt endp

; Caesar-only brute force (tries keys 1..25)
AutoCrack proc
    lea dx, txtAskC
    call PrintString
    lea dx, crackbuf
    mov ah, 0Ah
    int 21h

    lea si, crackbuf
    mov cl, [si+1]
    mov ch, 0
    cmp cl, 0
    jne AC_Typed

    cmp hasData, 0
    jne AC_Last
    lea dx, txtNoData
    call PrintString
    ret

AC_Last:
    lea si, cipher
    mov cl, msglen
    jmp AC_Start

AC_Typed:
    add si, 2

AC_Start:
    mov srcPtr, si
    mov srcLen, cl
    mov bestScore, 0
    mov bestKey, 0
    mov tryKey, 1

AC_Next:
    mov al, tryKey
    call DecryptWith

    lea dx, lblTry
    call PrintString
    mov al, tryKey
    call PrintNumber
    lea dx, lblColon
    call PrintString
    call PrintTrial

    call ScoreText
    cmp ax, bestScore
    jbe AC_NotBetter
    mov bestScore, ax
    mov al, tryKey
    mov bestKey, al

AC_NotBetter:
    cmp tryKey, 13
    jne AC_NoPause
    lea dx, txtMore
    call PrintString
    mov ah, 07h
    int 21h

AC_NoPause:
    inc tryKey
    cmp tryKey, 25
    jbe AC_Next

    cmp bestKey, 0
    jne AC_Show
    lea dx, txtNoLet
    call PrintString
    ret

AC_Show:
    lea dx, lblBest
    call PrintString
    mov al, bestKey
    call PrintNumber

    mov al, bestKey
    call DecryptWith
    lea dx, lblDec
    call PrintString
    call PrintTrial

    lea dx, txtNote
    call PrintString
    ret
AutoCrack endp

; AL = key. Decrypts source text into trial
DecryptWith proc
    push bx
    push cx
    push si
    push di
    mov bl, 26
    sub bl, al
    mov si, srcPtr
    lea di, trial
    mov cl, srcLen
    mov ch, 0
    call CaesarRun
    pop di
    pop si
    pop cx
    pop bx
    ret
DecryptWith endp

PrintTrial proc
    push cx
    push si
    lea si, trial
    mov cl, srcLen
    mov ch, 0
    call PrintChars
    pop si
    pop cx
    ret
PrintTrial endp

; Returns AX = English-likeness score for trial
ScoreText proc
    push bx
    push cx
    push dx
    push si
    push di
    xor dx, dx
    lea si, trial
    mov cl, srcLen
    mov ch, 0

SC_Loop:
    mov al, [si]
    call ToUpper
    cmp al, 'A'
    jb  SC_Next
    cmp al, 'Z'
    ja  SC_Next

    sub al, 'A'
    mov bl, al
    xor bh, bh
    mov al, freq[bx]
    xor ah, ah
    add dx, ax

    cmp cx, 1
    je  SC_Next
    mov al, [si+1]
    call ToUpper
    mov ah, al
    mov al, [si]
    call ToUpper

    push cx
    lea di, pairs
    mov cx, NPAIRS
SC_Pair:
    cmp ax, [di]
    je  SC_Bonus
    add di, 2
    loop SC_Pair
    jmp SC_PairEnd
SC_Bonus:
    add dx, 10
SC_PairEnd:
    pop cx

SC_Next:
    inc si
    loop SC_Loop

    mov ax, dx
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    ret
ScoreText endp

end main
