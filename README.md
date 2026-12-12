<p align="center"><img src="logo.png" width="160" alt="Chomero logo"></p>

# Chomero FPS Sound Setup

ตัวติดตั้งเสียงสำหรับเกม FPS บน Windows แบบคลิกไม่กี่ที: **ได้ยินเสียงเท้าชัดและไกลขึ้น เสียงปืน/ระเบิดเบาลง และเสียงเท้าหรือเสียงเพื่อนไม่หายตอนยิงกัน** มีโหมดฟังเพลงแยก สลับด้วยปุ่มลัดได้

## ดาวน์โหลด

**[⬇ Chomero-FPS-Sound-Setup.zip](https://github.com/Chomero/chomero-fps-sound-setup/releases/latest/download/Chomero-FPS-Sound-Setup.zip)**

แตก zip แล้วดับเบิลคลิก `Chomero FPS Sound Setup.exe` (วิธีละเอียดอยู่ใน `อ่านก่อน.txt`)

## ติดตั้งอะไรบ้าง

ตัวติดตั้งโหลดโปรแกรมจากเว็บทางการตอนติดตั้ง (ต้องต่อเน็ต) ไม่ได้แนบโปรแกรมของคนอื่นมาในไฟล์

| โปรแกรม | หน้าที่ | ที่มา |
|---|---|---|
| Equalizer APO | ตัวปรับเสียงของ Windows | [sourceforge.net/projects/equalizerapo](https://sourceforge.net/projects/equalizerapo/) |
| Peace | หน้าจอคุม EQ + ปุ่มสลับโหมด | [sourceforge.net/projects/peace-equalizer-apo-extension](https://sourceforge.net/projects/peace-equalizer-apo-extension/) |
| ReaPlugs (ReaXcomp, ReaComp) | ยกเสียงเบา / กดเบสระเบิด | [reaper.fm/reaplugs](https://www.reaper.fm/reaplugs/) |
| LoudMax | กดเพดานเสียงปืน | [loudmax.blogspot.com](https://loudmax.blogspot.com/) |

## ค่าเสียง

- **โหมดเกม** (Ctrl + Alt + 1): EQ → ReaXcomp (กดเฉพาะเบสต่ำกว่า 150 Hz) → ReaComp แบบขนาน (ยกเสียงเบา +12 dB โดยไม่กดเสียงต้นฉบับ) → LoudMax กดเพดานที่ -16 dB
- **โหมดฟังเพลง** (Ctrl + Alt + 2): EQ อย่างเดียว ไม่มีตัวบีบเสียง
- มีค่าให้เลือก 2 แบบตอนติดตั้ง: **FiiO JD10** (จูนเฉพาะรุ่น อิง AutoEq) หรือ **หูฟังรุ่นอื่น** (ค่ากลาง)

## โครงสร้างไฟล์

| ไฟล์ | |
|---|---|
| `Chomero FPS Sound Setup.exe` | ตัวติดตั้ง (สร้างจาก `files\` ด้วย IExpress ของ Windows) |
| `Setup (ถ้า exe ถูกบล็อก).cmd` | ใช้แทน exe ถ้าแอนตี้ไวรัสบล็อก |
| `files\` | สคริปต์ติดตั้ง (`setup.ps1`) + preset ของ Peace + `FPS_chain.txt` |
| `_build\build.cmd` | สร้าง exe ใหม่หลังแก้ไฟล์ใน `files\` หรือเปลี่ยน `logo.png` |
