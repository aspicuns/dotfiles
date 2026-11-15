# Plymouth Sessiz Açılış ve Arch Linux Logo Kılavuzu

Bu kılavuz, hibrit Intel + NVIDIA grafik kartına sahip (Intel TigerLake-H UHD Graphics `i915` + NVIDIA GeForce RTX 3050 Ti Mobile `nvidia-open-dkms`) sistemlerde Plymouth ile Arch Linux logolu, akıcı ve tamamen sessiz (silent boot) bir açılış deneyiminin nasıl yapılandırılacağını adım adım açıklar.

---

## 1. Donanım Mimarisi ve Ön Koşullar

### 1.1 GPU Mimarisi ve Early KMS Önemi
Sistemde çift GPU bulunmaktadır:
- **Entegre GPU (iGPU)**: Intel UHD Graphics (TigerLake-H GT1) -> Sürücü: `i915`
- **Ayrık GPU (dGPU)**: NVIDIA GeForce RTX 3050 Ti Mobile -> Sürücü: `nvidia-open-dkms`

Laptop dahili ekranı doğrudan Intel iGPU'ya bağlıdır; NVIDIA kartı PRIME render offload amacıyla kullanılır. Bu nedenle Plymouth'un açılışta anında görüntü verebilmesi ve çözünürlük kırpışması (mode-switching flicker) yaşamaması için **Intel `i915` sürücüsünün Early KMS (Kernel Mode Setting) olarak initramfs içerisine dahil edilmesi zorunludur**.

### 1.2 Paket Durumu
- `plymouth` paketi resmi Arch depolarında mevcuttur ve sistemde kuruludur.
- Tercih edilen Arch teması AUR üzerinden kurulmalıdır.

---

## 2. Tema Seçenekleri ve Kurulum

Sisteminizde kullanabileceğiniz başlıca 3 tema seçeneği bulunmaktadır:

### Seçenek A: `plymouth-theme-arch-breeze-git` (Önerilen)
KDE Plasma / Breeze tarzında modern, şık ve dönen göstergeli Arch Linux logosu sunar.
```bash
paru -S plymouth-theme-arch-breeze-git
```

### Seçenek B: `plymouth-theme-arch-logo`
Ortada sade Arch Linux logosu ve altında Debian/Ubuntu tarzı nabız atan noktalar (pulse dots) içerir.
```bash
paru -S plymouth-theme-arch-logo
```

### Seçenek C: `bgrt` (Dahili OEM Logosu)
Donanım üreticinizin (Lenovo, ASUS, Dell vb.) UEFI BIOS logosunu masaüstüne kadar kesintisiz taşır. Ek paket gerektirmez; Plymouth ile birlikte kurulu gelir.

---

## 3. Sistem Yapılandırması (Adım Adım)

### Adım 1: `/etc/mkinitcpio.conf` Düzenlemesi

Dosyayı root yetkisiyle açın:
```bash
sudo nano /etc/mkinitcpio.conf
```

Aşağıdaki iki kritik ayarı uygulayın:

#### 1. Early KMS Modülü Ekleme:
Dahili Intel ekran kartının initramfs başlangıcında hemen yüklenmesi için `MODULES` satırına `i915` ekleyin:
```ini
MODULES=(i915)
```

#### 2. Kanca (HOOKS) Sıralamasını Düzeltme:
`kms` kancası mutlaka `plymouth` kancasından **ÖNCE** yer almalıdır. Aksi halde Plymouth grafik sürücüsü yüklenmeden başlamaya çalışır ve siyah ekran veya kırpışma oluşur:

```ini
HOOKS=(base udev autodetect microcode modconf kms plymouth keyboard keymap consolefont block filesystems fsck)
```

> **Önemli Sıralama Kuralı**: `udev` -> `kms` -> `plymouth`.

---

### Adım 2: `/etc/default/grub` Kernel Parametreleri Düzenlemesi

Açılış sırasında çekirdek ve udev mesajlarının ekrana dökülmesini engelleyip Plymouth'u aktifleştirmek için GRUB ayarlarını güncelleyin:

```bash
sudo nano /etc/default/grub
```

`GRUB_CMDLINE_LINUX_DEFAULT` satırını aşağıdaki gibi güncelleyin:

```ini
GRUB_CMDLINE_LINUX_DEFAULT="quiet splash loglevel=3 rd.udev.log_priority=3 vt.global_cursor_default=0"
```

#### Parametrelerin Anlamları:
- `quiet`: Çekirdek açılış loglarını (kernel banner & driver probe) susturur.
- `splash`: Plymouth grafik motorunu ve tema animasyonunu tetikler.
- `loglevel=3`: Çekirdek günlük seviyesini hata (`KERN_ERR`) düzeyine kısıtlar; bilgilendirme mesajlarını gizler.
- `rd.udev.log_priority=3`: Initramfs erken kullanıcı alanında (early userspace) çalışan `systemd-udevd` servisinin çıktılarını susturur.
- `vt.global_cursor_default=0`: Sanal konsollardaki (TTY) yanıp sönen metin imlecini kapatır. Splash ekranının ortasında veya köşesinde imleç kırpışmasını tamamen yok eder.

---

### Adım 3: Temayı Aktifleştirme ve Sistemi Yeniden Derleme

Yapılan değişikliklerin çekirdek imajına ve önyükleyiciye işlenmesi için sırasıyla şu komutları çalıştırın:

```bash
# 1. Varsayılan Plymouth temasını arch-breeze olarak ayarla
sudo plymouth-set-default-theme -R arch-breeze

# 2. Tüm çekirdekler (linux-zen ve linux-lts) için initramfs imajlarını yeniden derle
sudo mkinitcpio -P

# 3. GRUB önyükleyici yapılandırmasını yeniden oluştur
sudo grub-mkconfig -o /boot/grub/grub.cfg
```

> **Not**: `plymouth-set-default-theme` komutundaki `-R` bayrağı, initramfs imajını otomatik olarak yenilemeye çalışır; ancak birden fazla çekirdek kurulu olduğunda (örn. `linux-zen` ve `linux-lts`), her iki çekirdeğin de tam güncellenmesi için `sudo mkinitcpio -P` komutunu açıkça çalıştırmak en güvenli yoldur.

---

## 4. Canlı Test (Yeniden Başlatmadan Doğrulama)

Sistemi yeniden başlatmadan Plymouth temasının nasıl göründüğünü Wayland/X11 üzerinde doğrudan test edebilirsiniz:

```bash
sudo plymouthd ; sudo plymouth --show-splash ; sleep 4 ; sudo plymouth --quit
```

Bu komut:
1. `plymouthd` arka plan servisini başlatır.
2. Ekranda seçilen açılış temasını (örneğin Arch Breeze) 4 saniye boyunca tam ekran gösterir.
3. Temiz bir şekilde sonlandırır.

> **Wayland / Hyprland Ortamı İçin Uyarı**:
> Hyprland gibi Wayland pencere yöneticilerinde `sudo` ile komut çalıştırıldığında ortam değişkenleri (`$WAYLAND_DISPLAY` / `$DISPLAY`) aktarılmayabilir veya DRM master erişimi aktif kompozitör ile çakışabilir. Canlı test komutu Hyprland oturumu içerisindeyken grafik ekranı çizemezse:
> 1. Bir sanal konsola (TTY) geçin (`Ctrl + Alt + F3`).
> 2. Kullanıcı adınız ve şifrenizle oturum açıp testi orada çalıştırın.
> 3. Veya doğrudan sistemi yeniden başlatarak (`sudo reboot`) açılış animasyonunu gözlemleyin.

---

## 5. Doğrulama ve Teşhis (Troubleshooting)

### 5.1 Aktif ve Mevcut Temaları Kontrol Etme
```bash
# Yüklü temaları listele
plymouth-set-default-theme --list

# Şu an aktif varsayılan temayı sorgula
plymouth-set-default-theme
```
*Beklenen çıktı:* `arch-breeze`.

### 5.2 Initramfs İmajının İçeriğini Denetleme
Plymouth kancasının ve dosyalarının çekirdek imajına başarıyla girdiğini doğrulamak için:
```bash
sudo lsinitcpio /boot/initramfs-linux-zen.img | grep plymouth
```
*Beklenen çıktı:* `/usr/bin/plymouth`, `/usr/bin/plymouthd`, `/etc/plymouth/plymouthd.conf` ve tema dosyaları listelenmelidir.

> **İzin Notu**: Arch Linux üzerinde `/boot/initramfs-*.img` imajları güvenlik nedeniyle `0600` (`-rw------- 1 root root`) dosya izinleriyle oluşturulur. Bu nedenle `lsinitcpio` komutunun imaj dosyasını okuyabilmesi için `sudo` (root yetkisi) ile çalıştırılması zorunludur.

### 5.3 GRUB Yapılandırmasını Doğrulama
```bash
sudo grep -E "quiet splash" /boot/grub/grub.cfg
```
*Beklenen çıktı:* `linux ... quiet splash loglevel=3 rd.udev.log_priority=3 vt.global_cursor_default=0` satırlarını içermelidir.

### 5.4 Olası Sorunlar ve Çözümleri

| Sorun | Neden | Çözüm |
|---|---|---|
| **Siyah Ekran / Gecikmeli Splash** | KMS kancası eksik veya `plymouth` sonrasında | `/etc/mkinitcpio.conf` içinde `kms` kancasını `plymouth` öncesine alın ve `MODULES=(i915)` ekleyin. `sudo mkinitcpio -P` çalıştırın. |
| **Açılışta Yazıların Akması** | GRUB parametreleri eksik | `/etc/default/grub` dosyasında `quiet splash loglevel=3 rd.udev.log_priority=3` bulunduğundan emin olup `sudo grub-mkconfig -o /boot/grub/grub.cfg` çalıştırın. |
| **Ortada Yanıp Sönen İmleç** | TTY imleci kapatılmamış | `vt.global_cursor_default=0` parametresini GRUB satırına ekleyin. |
| **Tema Yüklenemedi Hatası** | Tema paketi kurulmamış | `paru -S plymouth-theme-arch-breeze-git` ile temanın kurulu olduğunu doğrulayın. |
