import UIKit

/// Both screens expose the image view that plays the hero, so the transition
/// can pick the right start/target view without knowing the screen type.
/// Chrome (background and labels) is faded separately from the hero source:
/// an ancestor at `alpha = 0` must never wrap the portal's source view.
@MainActor
protocol HeroTransitionSource: AnyObject {
    var activeHeroImageView: UIImageView? { get }
    var heroContentIdentifier: Int { get }
    func setHeroChromeAlpha(_ alpha: CGFloat)
}

final class GalleryViewController: UIViewController, HeroTransitionSource {

    private let options: HeroLaunchOptions
    private let scrollView = UIScrollView()
    private let stack = UIStackView()
    private let titleLabel = UILabel()
    private let subtitleLabel = UILabel()
    private(set) var cards: [GalleryCardView] = []

    var activeHeroImageView: UIImageView? {
        selectedIndex.flatMap { $0 < cards.count ? cards[$0].imageView : nil }
    }
    var heroContentIdentifier: Int { selectedIndex ?? 0 }
    func setHeroChromeAlpha(_ alpha: CGFloat) {}
    private var selectedIndex: Int?
    private var didAutoAct = false

    init(options: HeroLaunchOptions) {
        self.options = options
        super.init(nibName: nil, bundle: nil)
        title = "Gallery"
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var prefersStatusBarHidden: Bool { true }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.04, green: 0.05, blue: 0.08, alpha: 1)
        buildScroll()
        buildCards()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard !didAutoAct, options.auto != .none else { return }
        didAutoAct = true

        if options.auto == .push {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
                self?.open(index: self?.options.openIndex ?? 0)
            }
        } else {
            pushSilently(index: options.openIndex)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
                self?.navigationController?.popViewController(animated: true)
            }
        }
    }

    func open(index: Int) {
        guard index < cards.count else { return }
        selectedIndex = index
        let detail = DetailViewController(index: index)
        navigationController?.pushViewController(detail, animated: true)
    }

    private func pushSilently(index: Int) {
        guard index < cards.count else { return }
        selectedIndex = index
        let detail = DetailViewController(index: index)
        navigationController?.pushViewController(detail, animated: false)
    }

    // MARK: - Layout

    private func buildScroll() {
        titleLabel.text = "Portal heroes"
        titleLabel.textColor = .white
        titleLabel.font = .systemFont(ofSize: 30, weight: .bold)

        subtitleLabel.text = "Tap a card: the image is mirrored by a portal, not snapshotted"
        subtitleLabel.textColor = UIColor.white.withAlphaComponent(0.55)
        subtitleLabel.font = .systemFont(ofSize: 13)
        subtitleLabel.numberOfLines = 2

        stack.axis = .vertical
        stack.spacing = 18
        stack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(stack)
        view.addSubview(scrollView)

        let header = UIStackView(arrangedSubviews: [titleLabel, subtitleLabel])
        header.axis = .vertical
        header.spacing = 6
        stack.addArrangedSubview(header)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 22),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),

            stack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 4),
            stack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -28),
            stack.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor),
            stack.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor),
        ])
    }

    private func buildCards() {
        let indices = Array(0..<6)
        var row: UIStackView?
        for (position, index) in indices.enumerated() {
            if position % 2 == 0 {
                let newRow = UIStackView()
                newRow.axis = .horizontal
                newRow.spacing = 12
                newRow.distribution = .fillEqually
                stack.addArrangedSubview(newRow)
                row = newRow
            }
            let card = GalleryCardView(index: index)
            card.onTap = { [weak self] in self?.open(index: index) }
            cards.append(card)
            row?.addArrangedSubview(card)
        }
        if indices.count % 2 == 1 {
            row?.addArrangedSubview(UIView())
        }
    }
}

final class GalleryCardView: UIView {

    let imageView = UIImageView()
    private let caption = UILabel()
    var onTap: (() -> Void)?

    init(index: Int) {
        super.init(frame: .zero)

        imageView.image = HeroImageFactory.image(index: index)
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        imageView.layer.cornerRadius = 16
        imageView.layer.cornerCurve = .continuous
        imageView.backgroundColor = UIColor(white: 0.12, alpha: 1)
        imageView.isUserInteractionEnabled = true

        caption.text = "Frame \(index + 1)"
        caption.textColor = UIColor.white.withAlphaComponent(0.8)
        caption.font = .systemFont(ofSize: 14, weight: .medium)

        imageView.translatesAutoresizingMaskIntoConstraints = false
        caption.translatesAutoresizingMaskIntoConstraints = false
        addSubview(imageView)
        addSubview(caption)

        NSLayoutConstraint.activate([
            imageView.topAnchor.constraint(equalTo: topAnchor),
            imageView.leadingAnchor.constraint(equalTo: leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: trailingAnchor),
            imageView.heightAnchor.constraint(equalTo: imageView.widthAnchor, multiplier: 1 / HeroImageFactory.aspect),

            caption.topAnchor.constraint(equalTo: imageView.bottomAnchor, constant: 6),
            caption.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 2),
            caption.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor),
            caption.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])

        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tapped)))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    @objc private func tapped() {
        onTap?()
    }
}

final class DetailViewController: UIViewController, HeroTransitionSource {

    let index: Int
    let heroImageView = UIImageView()
    private let backButton = UIButton(type: .system)
    private let titleLabel = UILabel()
    private let bodyLabel = UILabel()
    private let backgroundView = UIView()

    var activeHeroImageView: UIImageView? { heroImageView }
    var heroContentIdentifier: Int { index }

    /// Everything except the hero image. Faded by the transition while the
    /// hero (and its portal source) stays in the render tree.
    private var chromeViews: [UIView] { [backgroundView, backButton, titleLabel, bodyLabel] }

    func setHeroChromeAlpha(_ alpha: CGFloat) {
        chromeViews.forEach { $0.alpha = alpha }
    }

    init(index: Int) {
        self.index = index
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var prefersStatusBarHidden: Bool { true }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
        backgroundView.backgroundColor = UIColor(red: 0.04, green: 0.05, blue: 0.08, alpha: 1)

        heroImageView.image = HeroImageFactory.image(index: index)
        heroImageView.contentMode = .scaleAspectFill
        heroImageView.clipsToBounds = true
        heroImageView.layer.cornerRadius = 22
        heroImageView.layer.cornerCurve = .continuous

        titleLabel.text = "Frame \(index + 1)"
        titleLabel.textColor = .white
        titleLabel.font = .systemFont(ofSize: 30, weight: .bold)

        bodyLabel.text = """
        The image above is a live view mirrored by a portal. While it grows \
        from the gallery thumbnail into the header it is composited by the \
        render server, so the fine dot grid stays sharp. A snapshot hero \
        would upscale a bitmap instead.
        """
        bodyLabel.textColor = UIColor.white.withAlphaComponent(0.62)
        bodyLabel.font = .systemFont(ofSize: 15)
        bodyLabel.numberOfLines = 0

        backButton.setTitle("‹ Back", for: .normal)
        backButton.setTitleColor(.white, for: .normal)
        backButton.titleLabel?.font = .systemFont(ofSize: 17, weight: .semibold)
        backButton.addTarget(self, action: #selector(goBack), for: .touchUpInside)

        for subview in [backgroundView] + chromeViews.dropFirst() + [heroImageView] {
            subview.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(subview)
        }

        NSLayoutConstraint.activate([
            backgroundView.topAnchor.constraint(equalTo: view.topAnchor),
            backgroundView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            backgroundView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            backgroundView.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            backButton.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 10),
            backButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),

            heroImageView.topAnchor.constraint(equalTo: backButton.bottomAnchor, constant: 12),
            heroImageView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            heroImageView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            heroImageView.heightAnchor.constraint(
                equalTo: heroImageView.widthAnchor,
                multiplier: 1 / HeroImageFactory.aspect
            ),

            titleLabel.topAnchor.constraint(equalTo: heroImageView.bottomAnchor, constant: 22),
            titleLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            titleLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),

            bodyLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 10),
            bodyLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            bodyLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
        ])
    }

    @objc private func goBack() {
        navigationController?.popViewController(animated: true)
    }
}
