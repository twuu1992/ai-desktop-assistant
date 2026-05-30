import AppKit
import SwiftUI
import Combine

@MainActor
final class StatusBarController: NSObject, NSPopoverDelegate {

    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let popover = NSPopover()
    let viewModel = UsageViewModel()

    private let fiveHourView = UsageIndicatorView(frame: .zero)
    private let sevenDayView = UsageIndicatorView(frame: .zero)
    private var cancellables = Set<AnyCancellable>()

    // Layout constants
    private let iconSize: CGFloat = 20
    private let iconSpacing: CGFloat = 4
    private let dividerWidth: CGFloat = 6

    override init() {
        super.init()
        setupStatusItem()
        setupPopover()
        observeViewModel()
    }

    // MARK: - Setup

    private func setupStatusItem() {
        guard let button = statusItem.button else { return }

        // Total width: [icon] spacing [divider] spacing [icon]
        let totalWidth = iconSize + iconSpacing + dividerWidth + iconSpacing + iconSize
        statusItem.length = totalWidth

        // Five-hour icon (left)
        fiveHourView.frame = NSRect(x: 0, y: 1, width: iconSize, height: iconSize)
        fiveHourView.symbolImage = NSImage(named: "clock_loader_10")
            ?? NSImage(systemSymbolName: "clock", accessibilityDescription: nil)

        // Divider
        let divider = NSTextField(labelWithString: "|")
        divider.font = .systemFont(ofSize: 11, weight: .thin)
        divider.textColor = .secondaryLabelColor
        divider.sizeToFit()
        divider.frame.origin = CGPoint(
            x: iconSize + iconSpacing,
            y: (button.bounds.height - divider.frame.height) / 2
        )

        // Seven-day icon (right)
        let sevenDayX = iconSize + iconSpacing + dividerWidth + iconSpacing
        sevenDayView.frame = NSRect(x: sevenDayX, y: 1, width: iconSize, height: iconSize)
        sevenDayView.symbolImage = NSImage(named: "calendar_clock")
            ?? NSImage(systemSymbolName: "calendar", accessibilityDescription: nil)

        button.addSubview(fiveHourView)
        button.addSubview(divider)
        button.addSubview(sevenDayView)

        button.action = #selector(togglePopover)
        button.target = self
    }

    private func setupPopover() {
        let hostingController = NSHostingController(
            rootView: ContentView().environmentObject(viewModel)
        )
        popover.contentViewController = hostingController
        popover.contentSize = NSSize(width: 280, height: 180)
        popover.behavior = .transient
        popover.delegate = self
    }

    private func observeViewModel() {
        viewModel.$state
            .receive(on: RunLoop.main)
            .sink { [weak self] state in self?.apply(state) }
            .store(in: &cancellables)
    }

    // MARK: - State

    private func apply(_ state: UsageViewModel.State) {
        switch state {
        case .loading, .error:
            fiveHourView.utilization = 0
            sevenDayView.utilization = 0
        case .loaded(let usage):
            fiveHourView.utilization = usage.fiveHour.utilization
            sevenDayView.utilization = usage.sevenDay.utilization
        }
    }

    // MARK: - Popover

    @objc private func togglePopover() {
        if popover.isShown {
            popover.close()
        } else if let button = statusItem.button {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
        }
    }
}
