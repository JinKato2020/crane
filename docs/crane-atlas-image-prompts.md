# クレーン図鑑の画像制作記録

アプリに収録する画像は機種ごとの一般的な構造を描いた実写調CG。メーカー固有の型式や装備の組合せを示す資料としては扱わない。画像は内蔵の画像生成を使用。

## OTAで写真を差し替える

図鑑の一覧と詳細は、取得した写真の縦横比に合わせて表示する。縦長・横長・正方形への変更は、同じファイル名・拡張子のまま写真を置き換えてOTAで配信できる。新しい名前や別形式の写真に変える場合は、画像を追加し、`crane_gallery.json` の該当する `asset` を拡張子なしの新しいファイル名に変更して一緒に配信する。

## 構造資料

- [コベルコ建機 クローラクレーンの構造資料](https://www.kobelcocm-global.com/products/cranes/conventional/pdf/c_crane/SL6000.pdf#page=11)
- [Liebherr フラットトップ・タワークレーン](https://www.liebherr.com/en-nz/tower-cranes/products/top-slewing-cranes/flat-top-ec-b-6571353)
- [Liebherr 岸壁コンテナクレーン](https://www.liebherr.com/en-us/maritime-cranes/products/port-equipment/ship-to-shore-container-cranes-4433170)

## 収録画像と作図指示

### クローラクレーンの外観

画像ファイル `atlas_mechanics_crawler_exterior_20261218.png`

```text
Use case: photorealistic-natural. Asset: landscape iPhone field guide for crane enthusiasts, industrial equipment portrait. Realistic high-end camera look, twilight in a real working location, blue-black steel with restrained amber rim light. Preserve enough exposure and separation to read individual mechanical parts even on a phone. The machine is the protagonist, imposing and lovingly observed. Use clean composition with margins, no printed text, no logos, no borders, no watermark. Real present-day industrial hardware, plausible geometry and load path, original generic machine.
Show one massive ochre-yellow lattice-boom crawler crane on a firm construction yard. Very low three-quarter view from beside the two black steel crawler tracks, with the complete angled triangulated main boom, boom-tip pulley and freely hanging single main hook block inside the frame. On the upper deck show a glazed cab, an A-frame with boom pendants, and thick rectangular stacks of rear counterweights. Track, rotating deck and boom foot visibly connect. Dramatic clouds behind the crane, quiet yard and wet steel. Full outline clear; no other cranes, no suspended cargo. Landscape 16:10 composition with room around the boom head.
```

### クローラクレーンの履帯

画像ファイル `atlas_mechanics_crawler_detail_20261218.png`

```text
Use case: photorealistic-natural. Asset: landscape iPhone field guide for crane enthusiasts, industrial equipment portrait. Realistic high-end camera look, twilight in a real working location, blue-black steel with restrained amber rim light. Preserve enough exposure and separation to read individual mechanical parts even on a phone. The machine is the protagonist, imposing and lovingly observed. Use clean composition with margins, no printed text, no logos, no borders, no watermark. Real present-day industrial hardware, plausible geometry and load path, original generic machine.
Ground-level three-quarter engineering close-up of one heavy ochre-yellow lattice-boom crawler crane (black steel tracks, glazed cab, rectangular charcoal counterweights, ochre boom base, practical handrails). The focus is a single broad crawler assembly at eye level with continuous steel track shoes carried by visible rollers, grounded on the yard. Above it show the compact seam between lower frame and rotating upper deck, glazed cab and part of the mounted boom base. Intricate bolted connections and machined pins, cohesive geometry. Frame the upper superstructure only as far as needed to show how it sits over the tracks. No need to show the boom tip. Landscape 16:10.
```

### タワークレーンの外観

画像ファイル `atlas_mechanics_tower_exterior_20261218.png`

```text
Use case: photorealistic-natural. Asset: landscape iPhone field guide for crane enthusiasts, industrial equipment portrait. Realistic high-end camera look, twilight in a real working location, blue-black steel with restrained amber rim light. Preserve enough exposure and separation to read individual mechanical parts even on a phone. The machine is the protagonist, imposing and lovingly observed. Use clean composition with margins, no printed text, no logos, no borders, no watermark. Real present-day industrial hardware, plausible geometry and load path, original generic machine.
Full-machine iconic three-quarter view of an original yellow-orange flat-top tower crane at a mid-rise construction site, seen from a distant low vantage. One continuous tall square lattice mast visibly extends to its base and carries a compact rotating head and cabin; a long straight horizontal triangular lattice lifting jib goes out to the right and a distinctly shorter counter-jib goes to the left with slabs of counterweight. A small trolley under the main jib and a taut vertical rope suspend a hook block. The tower has a true hammerhead flat-top outline without tall cathead, pendant stays, or luffing jib. Include both ends and mast foot in a wide landscape composition at sunset, separate the steel silhouette from the sky while retaining structural details.
```

### タワークレーンの塔頂

画像ファイル `atlas_mechanics_tower_detail_20261218.png`

```text
Use case: photorealistic-natural. Asset: landscape iPhone field guide for crane enthusiasts, industrial equipment portrait. Realistic high-end camera look, twilight in a real working location, blue-black steel with restrained amber rim light. Preserve enough exposure and separation to read individual mechanical parts even on a phone. The machine is the protagonist, imposing and lovingly observed. Use clean composition with margins, no printed text, no logos, no borders, no watermark. Real present-day industrial hardware, plausible geometry and load path, original generic machine.
A realistic elevated close-up of the rotating head of a yellow-orange flat-top tower crane at sunset. Show a yellow-orange square lattice mast entering at the bottom, the round low slewing platform at its top, the glazed operator cab beside it, galvanized grating and protective railings, and the near end of a long horizontal lattice jib branching to the right and shorter counter-jib with slab counterweights to the left. Dense mechanical forms but accurate and readable construction equipment, high contrast of dusk-blue steel and amber light. No tall superstructure, no suspended rope from random points. Landscape 16:10.
```

### 岸壁コンテナクレーンの外観

画像ファイル `atlas_mechanics_port_exterior_20261218.png`

```text
Use case: photorealistic-natural. Asset: landscape iPhone field guide for crane enthusiasts, industrial equipment portrait. Realistic high-end camera look, twilight in a real working location, blue-black steel with restrained amber rim light. Preserve enough exposure and separation to read individual mechanical parts even on a phone. The machine is the protagonist, imposing and lovingly observed. Use clean composition with margins, no printed text, no logos, no borders, no watermark. Real present-day industrial hardware, plausible geometry and load path, original generic machine.
Low three-quarter portrait of one immense modern ship-to-shore container gantry crane standing on twin quay rails above a container-terminal dock, the whole machine outlined. Dark steel-blue gantry frame, pale metallic structural members, small amber safety paint, a long nearly horizontal box/lattice boom extending over the water toward a container vessel moored alongside, shorter backreach over the dock. Include the hinge and upper A-frame, tall portal legs and grounded multiwheel bogies on the dock. A visible steel trolley runs along the boom and holds a level rectangular spreader under vertical wire falls. Calm dramatic blue hour and orderly small containers for scale. Wide 16:10 composition, full legs and boom tip in frame.
```

### 岸壁コンテナクレーンのスプレッダ

画像ファイル `atlas_mechanics_port_detail_20261218.png`

```text
Use case: photorealistic-natural. Asset: landscape iPhone field guide for crane enthusiasts, industrial equipment portrait. Realistic high-end camera look, twilight in a real working location, blue-black steel with restrained amber rim light. Preserve enough exposure and separation to read individual mechanical parts even on a phone. The machine is the protagonist, imposing and lovingly observed. Use clean composition with margins, no printed text, no logos, no borders, no watermark. Real present-day industrial hardware, plausible geometry and load path, original generic machine.
Realistic medium telephoto engineering close-up under a modern ship-to-shore crane at blue hour. Show the underside of a grey steel high horizontal gantry boom, a believable compact dark steel-blue trolley and adjacent glazed operator cabin, several vertical steel hoist lines descending to a vivid safety-yellow rectangular container spreader hovering just above an unmarked dark rust-red container roof. Show clear end beams and four corner engagement positions on the spreader, sharp corner fittings, pulleys and painted welded structures. Make the upper trolley–ropes–spreader assembly readable in one coherent landscape 16:10 composition. The load-handling assembly is a spreader, no giant hanging hook. Warm side light, crisp subdued industrial palette.
```

## 実在機種の現場事例

機体の構成をもとに独立した構図で作ったイメージCG。実際の機体や現場の配置を正確に再現する資料ではない。アプリの実機写真リンクはメーカーの掲載ページを開く。

- [Liebherrのシンガポール工事紹介](https://www.liebherr.com/en-gb/n/skyscraper-construction-in-singapore-world-first-for-liebherr-luffing-jib-cranes-26919-4715716)
- [施設所有者の竣工情報](https://www.ioiproperties.com.sg/portfolio/ioi-central-boulevard-towers)
- [Liebherrの岸壁クレーンの現場紹介](https://www.liebherr.com/en-gb/maritime-cranes/products/port-equipment/ship-to-shore-container-cranes-4311239)
- [DP Worldの岸壁レール延伸発表](https://www.dpworld.com/en/news/united-kingdom/quay-crane-rail-extension)

### `atlas_case_singapore_exterior`

Create a polished wide landscape 3:2 editorial engineering CGI image for a Japanese crane enthusiast field guide, realistic like a cinematic industrial photography hero, original scene. A huge yellow heavy duty luffing-jib tower crane rises through the open concrete central core of a 48-story modern Singapore office tower under construction, a second smaller-in-perspective matching machine working behind. Near crane visually dominant, full lattice boom and its tip with ample margin, steeply raised triangular lattice jib hinged at the rotating deck, short rear counterweight deck, operator cabin, raised rear mast/gantry and hoist luff ropes connecting correctly, a separate straight vertical hoist cable hangs from the jib tip toward the site. Realistic vertical lattice mast disappears through the unfinished concrete core; show steel, decking, and Singapore-like urban skyline subtle, no identifiable buildings required. Cinematic open daylight with a trace of warm early morning sun, blue gray urban setting, high visibility all machinery, clean understated industrial grading. Render a coherent structure, few clear engineering forms, no impossible cantilevers. No text, logos, watermark, labels, numbers, frames, collages, or graphic overlays. Design an original image from this text, no sourced or replicated photo.

### `atlas_case_singapore_core`

Wide landscape 3:2 industrial engineering CGI matching a polished realistic field-guide photo. Opened cross section of the upper concrete core of an office skyscraper under construction several levels above the city, seen from outside, showing HOW an internal climbing tower crane is borne by the building. A single straight yellow square cross-section lattice mast, four distinct parallel vertical corner chords, passing vertically through aligned rectangular floor openings. A single plainly visible paired set of robust charcoal steel beams span between opposite reinforced concrete core walls immediately at one floor and cradle the mast via a short structural collar. One higher floor opening also visible. Keep the yellow mast uninterrupted and the central support clear. No hydraulic diagram, machinery invented details, people, annotations, logos or words. Documentary engineering realism, natural dawn over a muted Singapore-like skyline, warm yellow crane, steel grey concrete. Compact frame with enough margins, main structure center-left, wide and highly readable on a smartphone. An independent conceptual CGI study diagram, original perspective, not a manufacturer photograph.

### `atlas_case_southampton_exterior`

Wide landscape 3:2 high-end industrial engineering CGI hero for crane enthusiasts, original scene viewed diagonally from a container ship's deck towards an English container quay, a massive grey-blue Megamax-class ship-to-shore portainer dominates the frame. Four vertical gantry legs grouped at the quayside, braced portal and tower pylon, long straight seaward box girder overhead reaching across the ship from the side, counter girder landward, triangular tension stays leading from portal crown to the boom, a small conspicuous warm-orange trolley below the horizontal boom, vertical cables to an orange container spreader above deck's rows. Parallel containers span the foreground with small gaps; do not depict mid-air handling with physically impossible orientation. Late afternoon maritime amber side light, cool realistic steel colors, sky and water, subtle scale, mechanically plausible. Show entire gantry top and far tip with margins, no text, logo, brand signage, box letters, labels, dashboards or watermark. Render a fresh camera angle, not a replica of an existing photograph.

### `atlas_case_southampton_spreader`

Wide landscape 3:2 editorial industrial engineering CGI, clear big machinery: a rail-mounted container trolley on a straight slate blue color box-girder beam of a large ship-to-shore container crane, its static four near-vertical hoist lines descend into the four corners of a clearly visible warm-orange rectangular ISO container lifting spreader directly above one understated blue intermodal container. An angled elevated side view from slightly above container roof level gives a visible rectangular spreader with FOUR outer corner guide assemblies, aligned lengthwise over the blue container, with clearly visible air gap. Several container rows in soft focus below for scale with waterfront just glimpsed. Use original composition, warm realistic harbor daylight and crisp metal edges, purposeful single subject and generous breathing space, native realistic cinematic field-guide style. No hook, diagonal slings, illustration labels, letters, brands, watermark, people, or dimensions. Keep this an engineering concept CGI with believable connected hardware rather than a literal reference reconstruction.

## 横浜港ハンマーヘッドの実機写真

- [写真「Yokohama 20240210 122739.jpg」／Ka23 13（Wikimedia Commons、CC BY 4.0）](https://commons.wikimedia.org/wiki/File:Yokohama_20240210_122739.jpg)（[ライセンス](https://creativecommons.org/licenses/by/4.0/)）
- [写真「Hammerhead crane 03」／NEO-NEED（Wikimedia Commons、CC BY-SA 4.0）](https://commons.wikimedia.org/wiki/File:YOKOHAMA_HAMMERHEAD_-_Hammerhead_crane_03.jpg)（[ライセンス](https://creativecommons.org/licenses/by-sa/4.0/)）
- [横浜市の現地解説](https://www.welcome.city.yokohama.jp/blog/detail.php?blog_id=62)
- [土木学会関東支部の認定資料](https://jsce.or.jp/branch/kanto/04_isan/h30/h30_3.html)

## 東京スカイツリー建設中の実機写真

- [頂部の4基「Tokyo Sky Tree under construction 20101027-2.jpg」](https://commons.wikimedia.org/wiki/File:Tokyo_Sky_Tree_under_construction_20101027-2.jpg)
- [工事現場の全景「Tokyo Sky Tree under construction 20101103.jpg」](https://commons.wikimedia.org/wiki/File:Tokyo_Sky_Tree_under_construction_20101103.jpg)
- 写真はいずれも Namazu-tron 撮影、2010年11月3日。原画像を [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/) で収録。頂部写真はファイル名の日付と実際の撮影日が異なる。
- [IHI技報「ジブクライミングクレーン」](https://www.ihi.co.jp/technology/techinfo/contents_no/__icsFiles/afieldfile/2023/06/17/8c69156c92facd4cb1005debd3ccd85c.pdf) — 機種、基数、荷揚げと建て方の中継。
- [IHI技報「ビル建設用クライミングクレーン JCC-V720AH」](https://www.ihi.co.jp/technology/techinfo/contents_no/__icsFiles/afieldfile/2023/06/17/8cf2ed0db71265fd3ce47911e5384c52.pdf) — 主力機の定格荷重、作業半径、揚程。
- [大林組「タワークレーンの解体」](https://www.obayashi.co.jp/solution_technology/detail/skytree06.html) — 大型機4基と解体用クレーン3機種の手順。
