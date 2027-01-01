# Assets / provenance

Ниже — историческая запись для этапа 1. В первом пакете этапа 2 используются оригинальные процедурные модели именно ЭС2Г и 2ТЭ25КМ; первичный паспорт и лицензии: [docs/GEOMETRY_REFERENCES.md](docs/GEOMETRY_REFERENCES.md). Фото и схемы в репозитории/игре не копировались, операторская ливрея вымышленная Mainlines, товарные вагоны пока условные.
Все объекты, палитра, фиктивные марки ML-E и ML-F, полигон, станционные здания, надписи и UI созданы для этой проверки. Никаких фотографий, коммерческих моделей, ливрей существующих операторов, музыки или карт реальных объектов в сборке нет. Топология колеи из одного источника для видимого пути и движения. Габариты условных составов заданы в метрах; геометрия не претендует на узнаваемость реальных типов.

Список проверенных заводских страниц и условия для работы с настоящими модификациями: [docs/REFERENCES.md](docs/REFERENCES.md). Родство семейства не заменяет материалы о конкретной версии, в частности ICE не подменяет российский Сапсан. Не включать сторонние изображения, пока проверены не только модель и ракурс, но и право их распространять. Серия, исполнение, вид спереди и сбоку, крыша, тележки, кабина, размеры и права должны быть подтверждены **до** начала этапа 2.

Дистрибутив включает неизменённый FreeCager вместе с сопровождавшими его AUTHORS, COPYRIGHT, LICENSE и README; интерфейс GDExtension сохраняет исходное уведомление MIT.

0.2.1: цветовая схема красно-серая по ориентирам NVY, собственные надписи Mainlines; ни операторские логотипы, ни исходные фото и чертежи не копируются. Сведения о снятых размерных ориентирах: [REFERENCE_REVISION_021.md](docs/REFERENCE_REVISION_021.md).

### 0.5.8 source additions
- Poly Haven [leafy_grass](https://polyhaven.com/a/leafy_grass), Charlotte Baglioni, CC0; source metadata MD5 and source/final SHA-256, 2m texture measured width in `docs/TSW3_ITER5_MEADOW_SOURCES.json`. Original color + normalized normal + packed AO/rough/metal.
- ambientCG [Grass004](https://ambientcg.com/view?id=Grass004), CC0; official published archive size and all member ZIP CRC, original archive/member SHA-256, measured 1.4m coverage and final map hashes in `docs/TSW3_ITER5_LAWN_SOURCES.json`.
- Original Moscow panel sections, new garden paths/planting and opaque curved 3D sward geometry authored from lawful reference observation. No reference photograph is shipped. Alternative opaque tree mesh conditioner derives only from earlier attributed CC0 sources (`docs/TSW3_ITER5_OPAQUE_TREES.json`).

### Persistent 7: physical wood surfaces
Poly Haven `bark_brown_02`, Rob Tuytel, CC0, https://polyhaven.com/a/bark_brown_02 . Shipped 1K albedo and 768px normal + ARM; exact source and shipped checksums in `docs/TSW3_ITER7_BARK_SOURCES.json`; original source tree positions/indices, independent opaque wood and leaf surfaces. All station, civic furniture and path meshes are original procedural geometry; reference photos are not distributed.


## Stage 8 original non-musical audio

`game/assets/sound8/` contains 46 newly authored procedural mono Ogg Vorbis effects. No external sound recordings, protected music, sample-library material, or extracted Train Sim World assets. `manifest.json` records each exact shipped SHA-256, size, duration, nominal RMS and loop role. The source recipe is `tools/build_sound8.py` (Python/Numpy/SciPy/ffmpeg); signal synthesis is deterministic by seed, container serials may vary between Vorbis muxer invocations. These are original project assets for Mainlines; all published product and component references are factual architectural guidance, not copied sound bytes. See `docs/SOUND8_REVIEW.md`.
