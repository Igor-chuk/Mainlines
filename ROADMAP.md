## 0.3.3 · кандидат этапа 3
[Как играть, живые условия и полный аудит оставшихся пробелов](docs/LIVE_SERVICE.md). F2: динамическая погода, вымышленные рабочие события, грузовая доставка, отключаемые подсказки. H: начать погрузку/разгрузку стоящего на нужной станции состава. Состояние влажности/снега и прогресс груза сохраняются. Компактный 0.3.3 распаковать рядом с ПОЛНОЙ 0.3.2, 0.3.1 или 0.3.0, не поверх. Не заявлять весь парк, бесшовную карту, интернет-кооп или A770 60 FPS.

## Срез 0.3.2 · игровой редактор
[Как создать свою линию и проехать её](docs/ROUTE_WORKSHOP.md). F11: города, длины и изгибы перегонов, колея/питание, сохранение, импорт/экспорт. F2: персональный график остановок и станция назначения. Парк не расширялся; красивая финальная подача и измерение на A770 остаются открытыми. Компактный архив 0.3.2 распаковывается рядом с ПОЛНОЙ 0.3.1 или 0.3.0, не поверх.

## Текущая веха 0.3.1
Этап 3 продолжается. Семь игровых коридоров четырёх стран добавлены к двум существующим; проверена пересадка между линиями и совместимость. Ещё остаются национальный парк (в особенности 1435 мм), географическая детализация, независимый клиент через Интернет и проверка целевой GPU. Материалы и анимационный проход здесь не начинались.

# Текущий этап: 3 · механики и наполненная сеть
Переход с 0.2.4 подтверждён владельцем. 0.3.0 — первый проверяемый срез, а не окончание этапа. Уже доступны расписания с выбором обслуживаемых остановок, пассажиры и билет, точное сохранение мира, составность грузового, комната на двух игроков с живым ИИ, отдельный московский полигон и карта движения. Следом: отдельные узнаваемые направления между городами, региональные средства физики/совместимости и расписаний, затем новые типы только по их собственным фотографиям и чертежам. Подтверждение 1440p60 остаётся за тестом на A770. [Полный контракт и ограничения](docs/STAGE3_DUTIES.md).

# Production gates
| Этап | Состояние |
|---|---|
| 0. Основа | Код, однокомандный автономный запуск, профилировщик и стенд реализованы. Физический Vulkan/QHD-тест остаётся открытым. |
| 1. Блокинг | Кандидат на игровую проверку. Учебный рейс, развилка, оба класса составов, ИИ, состояния погоды, роли и стриминг доступны. |
| 2. Процедурная геометрия | Начат с разрешения владельца; первый проверочный пакет ЭС2Г + 2ТЭ25КМ и вымышленные станции. Не утверждён весь этап. Дальше — доработка после визуальной проверки владельца и референсы оставшихся серий согласно GDD. |
| 3–8 | См. утверждённый GDD §12; не входят в этот билд. |

Не подменять проезд на Arc A770 снимком, не переносить игровые заглушки в финальные модели и не сливать ветку в main без согласия.

### Subsequent rolling-stock backlog (owner request, 2026-12-31)
- Additional freight diesel nicknamed «Горбатый»: likely the 2ТЭ116 family,
  **exact modification to confirm with the owner and primary references**.
  Do not model until the graphical Persistent phase is accepted or the
  owner explicitly changes priorities. Find exact external, cab and
  roof photos and a matching dimensional drawing before geometry.

## Backlog after the graphical Persistent gate (owner direction, not started)

- Additional freight locomotive nicknamed «Горбатый»: likely 2ТЭ116 family, confirm the exact civilian modification; public photos and manufacturer drawings before any modeling.
- Russian **Сапсан (ЭВС)**, exact variant confirmed by public photographs and dimensioned manufacturer drawings before modeling, never substitute generic ICE. Separate artistically compressed full passenger Москва–Санкт-Петербург service on the existing-line-themed fictional route.
- Separate prospective **fictional high-speed** Москва–Санкт-Петербург route with «Белый кречет»: model only once exact public manufacturer visual references and drawings for the specific train are established; proposed civilian infrastructure remains schematic/artistic, not current or future engineering/operational geodata. Both lines and both trains available in free travel within compatible gameplay vehicle/route constraints. User selected both. Do not start modeling during current graphical Persistent cycles.
