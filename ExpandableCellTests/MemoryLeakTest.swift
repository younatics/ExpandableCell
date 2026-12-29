//
//  MemoryLeakTest.swift
//  ExpandableCellTests
//
//  Created by Lena Brusilovski on 17/10/2018.
//  Copyright © 2018 SeungyounYi. All rights reserved.
//
//  Verifies `autoReleaseDelegate`: when the table view leaves its window it
//  drops the strong `expandableDelegate` reference, avoiding a retain cycle.
//  The original test drove this through the demo app + a segue + a timed wait,
//  which was flaky. This exercises the exact `willMove(toWindow:)` behavior
//  directly, so it is deterministic and needs no app host.
//

import XCTest
import UIKit
@testable import ExpandableCell

@MainActor
class MemoryLeakTest: XCTestCase {

    func testLeavingWindowKeepsDelegateByDefault() {
        let tableView = ExpandableTableView()
        let delegate = StubExpandableDelegate()
        tableView.expandableDelegate = delegate

        // A pushed view controller takes the table out of its window; coming back must find it working.
        tableView.willMove(toWindow: nil)
        tableView.willMove(toWindow: UIWindow())

        XCTAssertNotNil(tableView.expandableDelegate)
    }

    func testMovingToWindowKeepsDelegate() {
        let tableView = ExpandableTableView()
        let delegate = StubExpandableDelegate()
        tableView.expandableDelegate = delegate

        // Moving *into* a window must not clear the delegate.
        tableView.willMove(toWindow: UIWindow())

        XCTAssertNotNil(tableView.expandableDelegate)
    }

    func testAutoReleaseDelegateEnabledDropsDelegateOnWindowRemoval() {
        let tableView = ExpandableTableView()
        tableView.autoReleaseDelegate = true
        let delegate = StubExpandableDelegate()
        tableView.expandableDelegate = delegate

        tableView.willMove(toWindow: nil)

        XCTAssertNil(tableView.expandableDelegate)
    }

    func testTableViewDoesNotRetainDelegate() {
        let tableView = ExpandableTableView()
        weak var weakDelegate: StubExpandableDelegate?
        autoreleasepool {
            let delegate = StubExpandableDelegate()
            weakDelegate = delegate
            tableView.expandableDelegate = delegate
        }
        XCTAssertNil(weakDelegate)
    }

    func testRowsAreHighlightableUnlessDelegateSaysOtherwise() {
        let tableView = ExpandableTableView()
        let delegate = StubExpandableDelegate()
        tableView.expandableDelegate = delegate

        // UIKit never selects a row that refuses highlighting, so a `false` default made every row dead to taps.
        XCTAssertTrue(tableView.tableView(tableView, shouldHighlightRowAt: IndexPath(row: 0, section: 0)))
    }

    func testOpenAndCloseAreReportedWithTheRowPosition() {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 640))
        let tableView = ExpandableTableView(frame: window.bounds)
        window.addSubview(tableView)
        let delegate = StubExpandableDelegate()
        delegate.rows = 3
        delegate.expandedCount = 2
        tableView.expandableDelegate = delegate
        tableView.reloadData()
        tableView.layoutIfNeeded()

        tableView.tableView(tableView, didSelectRowAt: IndexPath(row: 0, section: 0))
        XCTAssertEqual(delegate.opened, [IndexPath(row: 0, section: 0)])
        XCTAssertEqual(tableView.numberOfRows(inSection: 0), 5)

        // Data row 1 now sits below the two expanded rows.
        tableView.layoutIfNeeded()
        XCTAssertEqual(tableView.originalIndexPath(for: IndexPath(row: 3, section: 0)), IndexPath(row: 1, section: 0))
        tableView.tableView(tableView, didSelectRowAt: IndexPath(row: 3, section: 0))
        XCTAssertEqual(delegate.opened.last, IndexPath(row: 3, section: 0))

        tableView.closeAll()
        XCTAssertEqual(Set(delegate.closed), [IndexPath(row: 0, section: 0), IndexPath(row: 1, section: 0)])
        XCTAssertEqual(tableView.numberOfRows(inSection: 0), 3)

        tableView.layoutIfNeeded()
        tableView.tableView(tableView, didSelectRowAt: IndexPath(row: 2, section: 0))
        tableView.tableView(tableView, didSelectRowAt: IndexPath(row: 2, section: 0))
        XCTAssertEqual(delegate.closed.last, IndexPath(row: 2, section: 0))
        XCTAssertEqual(delegate.closed.count, 3)
    }

    func testReloadDataRefreshesTheCellsOfOpenRows() {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 640))
        let tableView = ExpandableTableView(frame: window.bounds)
        window.addSubview(tableView)
        let delegate = StubExpandableDelegate()
        delegate.rows = 2
        delegate.expandedCount = 1
        tableView.expandableDelegate = delegate
        tableView.reloadData()
        tableView.layoutIfNeeded()
        tableView.tableView(tableView, didSelectRowAt: IndexPath(row: 0, section: 0))
        let before = tableView.tableView(tableView, cellForRowAt: IndexPath(row: 1, section: 0))

        tableView.reloadData()

        let after = tableView.tableView(tableView, cellForRowAt: IndexPath(row: 1, section: 0))
        XCTAssertFalse(before === after)
        XCTAssertTrue(after === delegate.lastExpandedCells.first)
    }

    func testPlainDequeueSkipsTheCellsOfAnOpenRowThatScrolledAway() {
        let (tableView, held, retained) = tableWithAnOpenRowScrolledAway()

        for _ in 0..<4 {
            let cell = tableView.dequeueReusableCell(withIdentifier: "expanded")
            XCTAssertFalse(held.contains { $0 === cell })
        }
        withExtendedLifetime(retained) {}
    }

    func testIndexedDequeueSkipsTheCellsOfAnOpenRowThatScrolledAway() {
        let (tableView, held, retained) = tableWithAnOpenRowScrolledAway()

        let cell = tableView.dequeueReusableCell(withIdentifier: "expanded", for: IndexPath(row: 30, section: 0))

        XCTAssertFalse(held.contains { $0 === cell })
        withExtendedLifetime(retained) {}
    }

    /// A table whose first row is open, scrolled until that row's cells sit in the reuse queue.
    private func tableWithAnOpenRowScrolledAway() -> (ExpandableTableView, held: [UITableViewCell], retained: [AnyObject]) {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 200))
        window.isHidden = false
        let tableView = ExpandableTableView(frame: window.bounds)
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "expanded")
        window.addSubview(tableView)
        let delegate = StubExpandableDelegate()
        delegate.rows = 40
        delegate.expandedCount = 3
        delegate.dequeuesExpandedCells = true
        tableView.expandableDelegate = delegate
        tableView.reloadData()
        tableView.layoutIfNeeded()
        tableView.tableView(tableView, didSelectRowAt: IndexPath(row: 0, section: 0))
        tableView.layoutIfNeeded()
        let held = (1...3).map { tableView.tableView(tableView, cellForRowAt: IndexPath(row: $0, section: 0)) }
        // UIKit queues a cell for reuse only after the animation that inserted it has finished.
        RunLoop.current.run(until: Date().addingTimeInterval(0.6))

        tableView.contentOffset.y = 1200
        tableView.layoutIfNeeded()

        XCTAssertFalse(tableView.visibleCells.contains(held[0]))
        return (tableView, held, [window, delegate])
    }
}

/// Minimal `ExpandableDelegate` conformance for tests. Only the required
/// methods need bodies; the rest come from the protocol's default extension.
@MainActor
private final class StubExpandableDelegate: NSObject, ExpandableDelegate {
    func expandableTableView(_ expandableTableView: ExpandableTableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        UITableViewCell()
    }

    var rows = 0
    var expandedCount = 0
    var opened = [IndexPath]()
    var closed = [IndexPath]()
    var lastExpandedCells = [UITableViewCell]()
    var dequeuesExpandedCells = false

    func numberOfSections(in expandableTableView: ExpandableTableView) -> Int {
        1
    }

    func expandableTableView(_ expandableTableView: ExpandableTableView, numberOfRowsInSection section: Int) -> Int {
        rows
    }

    func expandableTableView(_ expandableTableView: UITableView, didOpenRowAt indexPath: IndexPath) {
        opened.append(indexPath)
    }

    func expandableTableView(_ expandableTableView: UITableView, didCloseRowAt indexPath: IndexPath) {
        closed.append(indexPath)
    }

    func expandableTableView(_ expandableTableView: ExpandableTableView, heightForRowAt indexPath: IndexPath) -> CGFloat {
        44
    }

    func expandableTableView(_ expandableTableView: ExpandableTableView, expandedCellsForRowAt indexPath: IndexPath) -> [UITableViewCell]? {
        guard expandedCount > 0 else { return nil }
        lastExpandedCells = (0..<expandedCount).map { _ in
            dequeuesExpandedCells ? expandableTableView.dequeueReusableCell(withIdentifier: "expanded")! : UITableViewCell()
        }
        return lastExpandedCells
    }

    func expandableTableView(_ expandableTableView: ExpandableTableView, heightsForExpandedRowAt indexPath: IndexPath) -> [CGFloat]? {
        expandedCount > 0 ? Array(repeating: 44, count: expandedCount) : nil
    }
}
