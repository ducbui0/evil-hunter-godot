# Evil Hunter Tycoon — Godot 4.7 Port

Bản port của dự án **Evil Hunter Tycoon** sang **Godot 4.7.2** với Spine 2D runtime (`spine-godot` 4.2) và giao diện UI port 1:1 từ Unity (`MainScene.unity`).

## Tính năng hiện có
- **Bản đồ & Công trình:** Tòa Thị Chính, Bệnh Viện, Nhà Trọ, Nhà Hàng, Quán Rượu, Lò Rèn, Trạm Giao Dịch, Cửa Hàng với lưới isometric và chế độ di chuyển công trình.
- **Thợ săn (Hunters):** 5 lớp nhân vật (`Berserker`, `Paladin`, `Ranger`, `Sorcerer`, `DarkKnight`), Spine 2D animation, A* pathfinding, 4 nhu cầu (`HP`, `Đói`, `Thể lực`, `Tâm trạng`), tính cách & tái sinh.
- **Chiến đấu & Quái vật:** 3 bãi săn ngoại ô (`Thuộc Địa`, `Tử Địa`, `Ma Giới`), Field Boss, hệ thống trang bị/cường hóa/bình máu.
- **Giao diện UI gốc Unity:** Tỷ lệ dọc `720×1280` với HUD trên/dưới, `BuildView`, `CharacterView`, `StorageView`, `BuildingPop`, `HunterDetailPop`, `HunterWaitSelectPop`, `InvateHunterPop`, `Itempop`.

## Chạy dự án
1. Mở **Godot 4.7+** và import `project.godot`.
2. Nhấn **F5** để chạy `scenes/main.tscn`.
