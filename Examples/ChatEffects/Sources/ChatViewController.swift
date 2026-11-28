import UIKit
import PortalKit

/// Chat screen. The visible wallpaper is drawn once; two hidden full-screen
/// gradients (incoming/outgoing) live behind the list at `alpha = 0` and are
/// replicated by the bubbles through `PortalView(matchesPosition: true)`.
final class ChatViewController: UIViewController {

    private let options: LaunchOptions
    private let collectionView: UICollectionView
    private let header = UIView()
    private let headerLabel = UILabel()
    private let inputBar = UIView()
    private let inputLabel = UILabel()
    private let wallpaper = ChatWallpaperView()
    private let incomingSource = GradientSourceView(spec: ChatViewController.incomingGradient)
    private let outgoingSource = GradientSourceView(spec: ChatViewController.outgoingGradient)

    private let collapsedGroupSpacing: CGFloat = 3
    private let sectionSpacing: CGFloat = 14
    private let sideInset: CGFloat = 6
    private let headerHeight: CGFloat = 64
    private let inputBarHeight: CGFloat = 64

    static let incomingGradient = GradientSpec(colors: [
        UIColor(red: 0.10, green: 0.34, blue: 0.52, alpha: 1),
        UIColor(red: 0.12, green: 0.55, blue: 0.62, alpha: 1),
        UIColor(red: 0.16, green: 0.44, blue: 0.75, alpha: 1),
        UIColor(red: 0.26, green: 0.30, blue: 0.70, alpha: 1),
    ])

    static let outgoingGradient = GradientSpec(colors: [
        UIColor(red: 0.52, green: 0.18, blue: 0.56, alpha: 1),
        UIColor(red: 0.80, green: 0.27, blue: 0.52, alpha: 1),
        UIColor(red: 0.93, green: 0.43, blue: 0.32, alpha: 1),
        UIColor(red: 0.97, green: 0.65, blue: 0.36, alpha: 1),
    ])

    /// Safe mode swaps the live portal for a static snapshot.
    var usesPrivateAPIs: Bool {
        didSet {
            guard usesPrivateAPIs != oldValue else { return }
            collectionView.reloadData()
        }
    }

    init(options: LaunchOptions) {
        self.options = options
        self.usesPrivateAPIs = !options.safeMode

        let layout = ChatViewController.makeLayout(
            groupSpacing: collapsedGroupSpacing,
            sectionSpacing: sectionSpacing,
            sideInset: sideInset
        )
        collectionView = UICollectionView(frame: .zero, collectionViewLayout: layout)
        super.init(nibName: nil, bundle: nil)
        collectionView.dataSource = self
        collectionView.delegate = self
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var prefersStatusBarHidden: Bool { true }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        buildHierarchy()
        buildChrome()
        collectionView.register(BubbleCell.self, forCellWithReuseIdentifier: "bubble")
        collectionView.backgroundColor = .clear
        collectionView.bounces = false
        collectionView.showsVerticalScrollIndicator = false
        collectionView.contentInset = UIEdgeInsets(
            top: headerHeight,
            left: 0,
            bottom: inputBarHeight,
            right: 0
        )
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if options.scrollOffset > 0 {
            collectionView.setContentOffset(
                CGPoint(x: 0, y: options.scrollOffset),
                animated: false
            )
        }
        if let label = options.dumpLabel {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
                self?.dumpProbe(label: label)
            }
        }
    }

    func scroll(to offset: CGFloat) {
        collectionView.setContentOffset(CGPoint(x: 0, y: offset), animated: false)
    }

    // MARK: - Hierarchy

    private func buildHierarchy() {
        wallpaper.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(wallpaper)

        // Hidden sources: in the layer tree, alpha 0, behind the list.
        for source in [incomingSource, outgoingSource] {
            source.alpha = 0
            source.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(source)
        }

        collectionView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(collectionView)

        header.translatesAutoresizingMaskIntoConstraints = false
        inputBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(header)
        view.addSubview(inputBar)

        NSLayoutConstraint.activate([
            wallpaper.topAnchor.constraint(equalTo: view.topAnchor),
            wallpaper.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            wallpaper.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            wallpaper.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            incomingSource.topAnchor.constraint(equalTo: view.topAnchor),
            incomingSource.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            incomingSource.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            incomingSource.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            outgoingSource.topAnchor.constraint(equalTo: view.topAnchor),
            outgoingSource.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            outgoingSource.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            outgoingSource.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            collectionView.topAnchor.constraint(equalTo: view.topAnchor),
            collectionView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            collectionView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            collectionView.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            header.topAnchor.constraint(equalTo: view.topAnchor),
            header.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            header.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            header.heightAnchor.constraint(equalToConstant: headerHeight),

            inputBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            inputBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            inputBar.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            inputBar.heightAnchor.constraint(equalToConstant: inputBarHeight),
        ])
    }

    private func buildChrome() {
        header.backgroundColor = UIColor(white: 0.05, alpha: 0.72)
        headerLabel.text = "‹  Lazy Var Chat"
        headerLabel.textColor = .white
        headerLabel.font = .systemFont(ofSize: 17, weight: .semibold)
        headerLabel.translatesAutoresizingMaskIntoConstraints = false
        header.addSubview(headerLabel)

        inputBar.backgroundColor = UIColor(white: 0.05, alpha: 0.72)
        inputLabel.text = "Сообщение"
        inputLabel.textColor = UIColor.white.withAlphaComponent(0.45)
        inputLabel.font = .systemFont(ofSize: 15)
        inputLabel.translatesAutoresizingMaskIntoConstraints = false
        inputBar.addSubview(inputLabel)

        NSLayoutConstraint.activate([
            headerLabel.leadingAnchor.constraint(equalTo: header.leadingAnchor, constant: 20),
            headerLabel.centerYAnchor.constraint(equalTo: header.centerYAnchor, constant: 8),

            inputLabel.leadingAnchor.constraint(equalTo: inputBar.leadingAnchor, constant: 24),
            inputLabel.centerYAnchor.constraint(equalTo: inputBar.centerYAnchor, constant: -4),
        ])
    }

    // MARK: - Layout

    private static func makeLayout(
        groupSpacing: CGFloat,
        sectionSpacing: CGFloat,
        sideInset: CGFloat
    ) -> UICollectionViewCompositionalLayout {
        let configuration = UICollectionViewCompositionalLayoutConfiguration()
        configuration.interSectionSpacing = sectionSpacing

        return UICollectionViewCompositionalLayout(sectionProvider: { sectionIndex, environment in
            let group = ChatFixture.groups[sectionIndex]
            let available = environment.container.contentSize.width - sideInset * 2
            let heights = group.messages.map {
                BubbleCell.bubbleSize(text: $0.text, maxBubbleWidth: available).height
            }
            let total = heights.enumerated().reduce(CGFloat.zero) { result, pair in
                result + pair.element + (pair.offset == heights.count - 1 ? 0 : groupSpacing)
            }

            let size = NSCollectionLayoutSize(
                widthDimension: .fractionalWidth(1),
                heightDimension: .absolute(total)
            )
            let layoutGroup = NSCollectionLayoutGroup.custom(layoutSize: size) { env in
                var items: [NSCollectionLayoutGroupCustomItem] = []
                var y: CGFloat = 0
                for height in heights {
                    items.append(
                        NSCollectionLayoutGroupCustomItem(
                            frame: CGRect(x: 0, y: y, width: env.container.contentSize.width, height: height)
                        )
                    )
                    y += height + groupSpacing
                }
                return items
            }

            let section = NSCollectionLayoutSection(group: layoutGroup)
            section.contentInsets = NSDirectionalEdgeInsets(
                top: 0, leading: sideInset, bottom: 0, trailing: sideInset
            )
            return section
        }, configuration: configuration)
    }

    // MARK: - Probe dump

    private func dumpProbe(label: String) {
        guard let window = view.window else { return }
        let scale = window.screen.scale
        let screenBounds = window.bounds
        let incomingFrame = incomingSource.convert(incomingSource.bounds, to: nil)
        let outgoingFrame = outgoingSource.convert(outgoingSource.bounds, to: nil)

        var bubbles: [[String: Any]] = []
        for cell in collectionView.visibleCells {
            guard let bubbleCell = cell as? BubbleCell,
                  let indexPath = collectionView.indexPath(for: cell)
            else { continue }

            let message = ChatFixture.groups[indexPath.section].messages[indexPath.item]
            let rect = cell.convert(bubbleCell.bubbleFrameInCell, to: nil)
            let spec = message.outgoing ? Self.outgoingGradient : Self.incomingGradient
            let sourceFrame = message.outgoing ? outgoingFrame : incomingFrame
            // Sample the thin gradient-only strips above and below the text,
            // away from the opaque header and input bar overlays.
            let cleanTop = headerHeight
            let cleanBottom = screenBounds.maxY - inputBarHeight - 4
            let yPoints = [rect.minY + 4, rect.maxY - 4].filter { $0 > cleanTop && $0 < cleanBottom }
            let probes = yPoints.map { y -> [String: Any] in
                let point = CGPoint(x: rect.midX, y: y)
                let expected = spec.color(atWindowPoint: point, frame: sourceFrame).rgba
                return [
                    "point": [point.x, point.y],
                    "expected": [expected.0, expected.1, expected.2, expected.3],
                ]
            }

            bubbles.append([
                "section": indexPath.section,
                "item": indexPath.item,
                "outgoing": message.outgoing,
                "rect": [rect.minX, rect.minY, rect.width, rect.height],
                "probes": probes,
            ])
        }

        let payload: [String: Any] = [
            "label": label,
            "scale": scale,
            "screen": [screenBounds.width, screenBounds.height],
            "contentOffset": collectionView.contentOffset.y,
            "usesPrivateAPIs": usesPrivateAPIs,
            "portalAvailable": PortalView.isAvailable,
            "sources": [
                "incoming": Self.incomingGradient.jsonValues(frame: incomingFrame),
                "outgoing": Self.outgoingGradient.jsonValues(frame: outgoingFrame),
            ],
            "bubbles": bubbles,
        ]

        do {
            let data = try JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted, .sortedKeys])
            let directory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            let url = directory.appendingPathComponent("chat_probe_\(label).json")
            try data.write(to: url)
            print("[ChatEffects] probe written to \(url.path)")
        } catch {
            print("[ChatEffects] probe failed: \(error)")
        }
    }
}

extension ChatViewController: UICollectionViewDataSource {

    func numberOfSections(in collectionView: UICollectionView) -> Int {
        ChatFixture.groups.count
    }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        ChatFixture.groups[section].messages.count
    }

    func collectionView(
        _ collectionView: UICollectionView,
        cellForItemAt indexPath: IndexPath
    ) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(
            withReuseIdentifier: "bubble",
            for: indexPath
        ) as! BubbleCell
        let group = ChatFixture.groups[indexPath.section]
        let message = group.messages[indexPath.item]
        cell.configure(
            message: message,
            isFirstInGroup: indexPath.item == 0,
            isLastInGroup: indexPath.item == group.messages.count - 1,
            source: message.outgoing ? outgoingSource : incomingSource,
            configuration: PortalConfiguration(usesPrivateAPIs: usesPrivateAPIs),
            maxBubbleWidth: collectionView.bounds.width - sideInset * 2
        )
        return cell
    }
}

extension ChatViewController: UICollectionViewDelegate {}

/// Chat wallpaper: a dark gradient with a sparse dot pattern. Deliberately
/// different from both hidden sources so the portals read as gradient bubbles.
final class ChatWallpaperView: UIView {

    private let gradient = CAGradientLayer()
    private let pattern = UIView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .black
        gradient.colors = [
            UIColor(red: 0.05, green: 0.07, blue: 0.12, alpha: 1).cgColor,
            UIColor(red: 0.07, green: 0.10, blue: 0.19, alpha: 1).cgColor,
            UIColor(red: 0.05, green: 0.08, blue: 0.16, alpha: 1).cgColor,
        ]
        gradient.startPoint = CGPoint(x: 0.5, y: 0)
        gradient.endPoint = CGPoint(x: 0.5, y: 1)
        layer.addSublayer(gradient)

        pattern.backgroundColor = UIColor(patternImage: Self.dotPattern())
        addSubview(pattern)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        gradient.frame = bounds
        pattern.frame = bounds
        CATransaction.commit()
    }

    private static func dotPattern() -> UIImage {
        let tile: CGFloat = 36
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: tile, height: tile))
        return renderer.image { context in
            UIColor(white: 1, alpha: 0.055).setFill()
            context.cgContext.fillEllipse(in: CGRect(x: tile / 2 - 1.5, y: tile / 2 - 1.5, width: 3, height: 3))
        }
    }
}
