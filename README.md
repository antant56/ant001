# Xiaomi Redmi Note 10 Pro Emulator สำหรับ PC (Windows 10 / 11)

ชุดสคริปต์และโปรไฟล์ **Android Emulator (AVD)** ที่จำลองสเปกของ **Xiaomi Redmi Note 10 Pro (`M2101K6G` / codename `sweet`)** สำหรับใช้งานบน Windows 10/11 — รองรับ **Google Play Store จริง**, การรันแอปและเกมจากไฟล์ **`.apk` / `.apks` / `.xapk` (พร้อมไฟล์ OBB)** โดยไม่ต้องติดตั้ง Android Studio ให้หนักเครื่อง

---

## สเปกที่จำลอง

| รายการ | ค่าที่ตั้งไว้ |
|---|---|
| รุ่นที่จำลอง | **Xiaomi Redmi Note 10 Pro (`M2101K6G` / `sweet`)** |
| หน้าจอ | 6.67 นิ้ว อัตราส่วน 20:9, ความละเอียด **1080 × 2400 (FHD+)**, **440 dpi (`xxhdpi`)** |
| ระบบปฏิบัติการ | **Android 13 (API Level 33)** พร้อม **Google Play Store** (รองรับรันแอป ARM/ARM64 บน PC `x86_64`) |
| หน่วยความจำ (RAM) | ปรับอัตโนมัติ **3 – 6 GB** ตาม RAM เครื่อง (6144 MB เมื่อ PC มี RAM ≥ 16 GB) |
| CPU Cores | ปรับอัตโนมัติ 2 – 6 Cores ตามจำนวน Thread ของ PC |
| พื้นที่เก็บข้อมูล | **16 GB** Internal Storage + **4 GB** Virtual microSD Card |
| ตัวเครื่องจำลอง | Custom Skin สี **Onyx Gray** พร้อมปุ่ม Volume Up/Down และปุ่ม Power/สแกนนิ้วด้านข้าง |

---

## ความต้องการระบบ (PC Windows)

- **ระบบปฏิบัติการ:** Windows 10 หรือ Windows 11 (64-bit)
- **CPU:** Intel หรือ AMD (x86_64) ที่รองรับและเปิด **Virtualization (Intel VT-x / AMD SVM)** ใน BIOS
- **RAM:** ขั้นต่ำ 8 GB (แนะนำ 16 GB ขึ้นไป)
- **พื้นที่ว่าง:** อย่างน้อย **15 – 20 GB** (ติดตั้งเริ่มต้นที่ `C:\Android\Sdk` และ `C:\Android\avd` เพื่อเลี่ยงปัญหา path ภาษาไทย)
- **อินเทอร์เน็ต:** ใช้สำหรับดาวน์โหลด JDK 17, Android SDK Command-Line Tools และ Android 13 Image ในครั้งแรก

---

## วิธีติดตั้งและใช้งานใน 3 ขั้นตอน

### ขั้นตอนที่ 1: ตรวจสอบความพร้อมเครื่อง
ดับเบิลคลิก **`0-Check-System.bat`** เพื่อเช็กสเปก Windows, Virtualization (VT-x / AMD-V), พื้นที่ว่าง และสถานะตัวเร่งความเร็ว

### ขั้นตอนที่ 2: ติดตั้งระบบและสร้างมือถือจำลอง (ทำครั้งแรกครั้งเดียว)
ดับเบิลคลิก **`1-Install-Setup.bat`** สคริปต์จะดำเนินการให้อัตโนมัติทั้งหมด:
1. ตรวจหาหรือติดตั้ง **Java JDK 17** (ผ่าน Winget หรือ Portable Temurin JDK 17)
2. ดาวน์โหลด **Android Command-Line Tools**, `platform-tools` (`adb`), `emulator` และ **Android 13 + Play Store (`x86_64`)**
3. ตั้งค่าตัวแปร `ANDROID_HOME` / `ANDROID_AVD_HOME` และสร้าง AVD ชื่อ `Redmi_Note_10_Pro` พร้อม Skin Onyx Gray
4. ตรวจสอบ Hardware Acceleration และช่วยเปิดใช้งาน **WHPX / AEHD** (หากระบบแจ้งให้ Restart PC กรุณารีสตาร์ท 1 ครั้ง)

### ขั้นตอนที่ 3: เปิดใช้งานมือถือจำลอง
ดับเบิลคลิก **`2-Start-RedmiNote10Pro.bat`** เพื่อเปิดหน้าต่างมือถือ Redmi Note 10 Pro

- หากต้องการตัวเลือกเพิ่มเติม (Cold Boot, โหมดไร้ขอบสำหรับเล่นเกม, ถ่ายภาพหน้าจอ, ส่งไฟล์เข้าเครื่อง, ปรับ RAM/CPU/Storage, Factory Reset) ให้เปิด **`4-Toolbox.bat`**

---

## วิธีติดตั้งแอปและเกม

### 1. โหลดจาก Google Play Store โดยตรง
1. เปิดเครื่องด้วย **`2-Start-RedmiNote10Pro.bat`**
2. เปิดแอป **Play Store** ในมือถือจำลองและลงชื่อเข้าใช้ด้วยบัญชี Google
3. ค้นหาและติดตั้งแอป/เกมได้เหมือนมือถือ Android จริง

### 2. ติดตั้งจากไฟล์ `.apk` / `.apks` / `.xapk` (รวมเกมที่มี OBB)
ทำได้ 2 วิธี:
- **วิธีลากวาง:** ลากไฟล์ `.apk`, `.apks` หรือ `.xapk` มาวางทับบน **`3-Install-APK.bat`**
- **วิธีเลือกจากโฟลเดอร์:** นำไฟล์ไปวางในโฟลเดอร์ **`apks\`** แล้วดับเบิลคลิก **`3-Install-APK.bat`** (หรือกดดับเบิลคลิกเพื่อเลือกไฟล์จากหน้าต่าง File Explorer ได้ทันที)

สคริปต์รองรับทั้ง APK เดี่ยว, Split APKs (`.apks`) และ XAPK พร้อมแตกไฟล์ OBB เข้า `/sdcard/Android/obb/` ให้อัตโนมัติ

---

## นำเข้าโปรไฟล์และ Skin เข้า Android Studio (สำหรับนักพัฒนาที่มี Android Studio อยู่แล้ว)

สคริปต์ **`scripts\configure-avd.ps1`** จะผสานโปรไฟล์และคัดลอก Skin ให้อัตโนมัติ หรือสามารถทำเองได้ดังนี้:
1. นำเข้าไฟล์ `profiles\redmi_note_10_pro_devices.xml` ใน **Android Studio → Device Manager → Create Virtual Device → Import Hardware Profiles**
2. คัดลอกโฟลเดอร์ `skins\redmi_note_10_pro` ไปไว้ที่ `<ANDROID_SDK>\skins\redmi_note_10_pro` แล้วเลือก Custom Skin ในการตั้งค่า AVD

---

## หมายเหตุสำคัญ: Google Play Store vs การแก้ `build.prop`

- ค่าเริ่มต้นใน `config\settings.json` ใช้ `ImageVariant` = `"google_apis_playstore"` ซึ่งเป็น **System Image ที่ Google รับรอง (Non-root)** เพื่อให้ใช้งาน **Google Play Store**, Google Play Services และแอป/เกมที่เช็ก Play Integrity ได้สมบูรณ์
- จึงไม่มีการดัดแปลงไฟล์ระบบ (`build.prop` ของ vendor) ในโหมดนี้ (ชื่ออุปกรณ์และรายละเอียดบางส่วนใน About Phone จะยังอ้างอิง Android Emulator)
- สำหรับผู้ใช้ขั้นสูงที่ต้องการสิทธิ์ **Root / `adb root`** เพื่อแก้ไข `build.prop` โดยไม่เน้นใช้ Play Store สามารถแก้ `"ImageVariant": "google_apis"` ใน `config\settings.json` แล้วรัน `1-Install-Setup.bat` (หรือ `scripts\setup.ps1 -ForceRecreate`) ได้

---

## แก้ปัญหาที่พบบ่อยบน Windows 10 / 11

1. **เปิด Emulator ไม่ขึ้น / ฟ้องเรื่อง Hardware Acceleration หรือ HAXM / AEHD**
   - ตรวจสอบว่าเปิด **Intel VT-x** หรือ **AMD SVM Mode** ใน BIOS แล้ว
   - คลิก **`4-Toolbox.bat` → เลือกเมนู `[9]` เปิดใช้งาน Hardware Acceleration** (ระบบจะขอสิทธิ์ Administrator เพื่อเปิด WHPX หรือติดตั้ง AEHD ให้เหมาะกับเครื่อง) จากนั้น **Restart Windows 1 ครั้ง**
   - *หมายเหตุ:* หากเครื่องเปิด **WSL2, Docker Desktop, Hyper-V หรือ Core Isolation (Memory Integrity)** อยู่ ระบบจะใช้ **WHPX** แทน AEHD โดยอัตโนมัติ

2. **หน้าต่าง Emulator ใหญ่ล้นจอ PC (Windows Scaling > 100%)**
   - เปิดไฟล์ `emulator.exe` (ใน `C:\Android\Sdk\emulator\emulator.exe`) → คลิกขวา **Properties → Compatibility → Change high DPI settings** → ติ๊ก **Override high DPI scaling behavior** แล้วเลือก **System**
   - หรือเลือก **`4-Toolbox.bat` → `[3]` เปิดโหมดไร้ขอบ (Frameless)** เพื่อลดพื้นที่ขอบตัวเครื่อง

3. **เปิด Play Store หรือเบราว์เซอร์ใน Emulator แล้วไม่มีเน็ต (ทั้งที่ PC ต่อเน็ตอยู่)**
   - **`2-Start-RedmiNote10Pro.bat`** ส่งค่า `-dns-server 8.8.8.8,1.1.1.1` ให้โดยอัตโนมัติแล้ว หากยังมีปัญหาให้ลองปิด-เปิด Wi-Fi ในแถบ Quick Settings ของมือถือจำลอง หรือรัน **Cold Boot** จาก `4-Toolbox.bat` เมนู `[2]`

4. **Windows ชื่อผู้ใช้ (Username) เป็นภาษาไทย**
   - ชุดสคริปต์นี้ตั้งค่า `SdkRoot` (`C:\Android\Sdk`) และ `AvdHome` (`C:\Android\avd`) เป็นโฟลเดอร์ภาษาอังกฤษทั้งหมด เพื่อป้องกันบั๊กของ `emulator.exe` ที่อ่าน path ภาษาไทยไม่ได้
