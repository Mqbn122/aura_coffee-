# AURA COFFEE — Flutter + Django REST Framework + SQLite

Энэхүү төсөл нь **Flutter** мобайл/вэб аппликейшн болон **Django REST Framework (DRF) + SQLite** backend серверээс бүрдсэн specialty кофе захиалгын бүрэн систем юм.

## 1. Backend болон админ

Төслийн үндсэн хавтсанд терминал нээгээд ажиллуулна.

```bash
cd drf_backend
python3 manage.py runserver
```

Энэ Mac дээр төслийн бэлэн Python орчин болон SQLite санг ашиглана.
http://127.0.0.1:8000/ хаягаар админ хэсэгт орно.
Демо админ хэрэглэгч нь `admin@auracoffee.mn`, нууц үг нь `Admin2026!`.

## 2. Flutter апп

Төслийн үндсэн хавтсанд хоёр дахь терминал нээгээд ажиллуулна.

```bash
cd flutter_app
flutter run
```

Төхөөрөмж асуувал Chrome-ийг сонгоно. Chrome-ийг шууд сонгох команд нь `flutter run -d chrome`.
Android эмулятор 10.0.2.2, Chrome болон iOS симулятор 127.0.0.1 хаягаар холбогдоно.

Админд бүтээгдэхүүний нэр, үндсэн үнэ, зураг эсвэл бэлэн эсэхийг засаад хадгална.
Flutter-ийн **Цэс** ойролцоогоор 4 секунд тутамд шинэчлэгдэнэ. Нүүрэнд онцлох бүтээгдэхүүнүүд харагдана.
Хэмжээ тус бүрийн борлуулах үнийг тухайн бүтээгдэхүүний хувилбарын мөрөнд засна.

## 3. Онцлох UI / Анимацийн бүрэлдэхүүнүүд (Хамгаалалтад)

| Онцлох функц | Файлын байршил | Ашигласан технологи |
|---|---|---|
| Цасан ширхэгтэй курсор (Мөс эффект) | `lib/core/widgets/snowflake_cursor_overlay.dart` | `Listener` + `CustomPainter` + `AnimationController` |
| Интерактив Бариста Баавгай (Нүд дагах / Нүдээ таглах) | `lib/core/widgets/auth_coffee_bear.dart` | `CustomPainter` + `AnimationController` + Focus tracking |
| Login ↔ Register 3D эргэлт | `lib/features/profile/profile_screen.dart` | `AnimatedSwitcher` + `Matrix4.rotationY` |
| Home 3D Tilt & Spotlight Bento карт | `lib/core/widgets/tilt_spotlight_card.dart` | `Matrix4` perspective (`setEntry(3,2,0.001)`) + `RadialGradient` |
| Сагс руу нисэх анимаци | `lib/core/widgets/fly_to_cart_layer.dart` | `OverlayEntry` + Квадрат Безье муруй |
| Үнийн дүн гүйж өөрчлөгдөх | `lib/core/widgets/animated_price_text.dart` | `TweenAnimationBuilder<double>` |
| Дээрээс кофе асгах амьд анимаци | `lib/core/widgets/coffee_pour_cup.dart` | `CustomPainter` + давхарласан шингэн/уур/мөс |
| Lottie халуун инээмсэглэсэн кофе | `assets/lottie/hot_smiling_coffee.json` | `lottie` (`Lottie.asset`) |
| Нэгдсэн Dark / Light горим | `lib/core/theme/aura_theme.dart` + `aura_providers.dart` | `Riverpod StateProvider<ThemeMode>` |
| Хөвдөг сагсны тууз | `lib/core/widgets/floating_cart_bar.dart` | Барааны тоо болон нийт үнэ |
