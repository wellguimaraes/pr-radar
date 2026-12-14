import Foundation

/// The input is already ordered by activity. Rank each stack by its first
/// visible member, but display the members in branch dependency order.
public struct PullStack: Identifiable {
    public let id: String
    public let cards: [ActivityCard]

    private struct Branch: Hashable {
        let repository: String
        let name: String
    }

    public static func group(_ cards: [ActivityCard], showing include: (ActivityCard) -> Bool) -> [PullStack] {
        var heads: [Branch: [Int]] = [:]
        for (index, card) in cards.enumerated() {
            guard let name = card.headBranch else { continue }
            heads[Branch(repository: card.repository.lowercased(), name: name), default: []].append(index)
        }

        var children: [Int: [Int]] = [:]
        var roots = Set(cards.indices)
        for (index, card) in cards.enumerated() {
            guard let base = card.baseBranch else { continue }
            let branch = Branch(repository: card.repository.lowercased(), name: base)
            guard let candidates = heads[branch] else { continue }
            let matches = candidates.filter { $0 != index && card.canFollow(cards[$0]) }
            // A reused branch name alone cannot identify the parent.
            guard matches.count == 1, let parent = matches.first else { continue }
            children[parent, default: []].append(index)
            roots.remove(index)
        }

        // Traverse before filtering: a PR without events can link two that have them.
        var ranked: [(rank: Int, stack: PullStack)] = []
        var visited = Set<Int>()
        for root in roots {
            var pending = [root]
            var visible: [Int] = []
            while let index = pending.popLast() {
                visited.insert(index)
                if include(cards[index]) { visible.append(index) }
                if let next = children[index] { pending.append(contentsOf: next.reversed()) }
            }
            if let rank = visible.min() {
                ranked.append((rank, PullStack(id: cards[root].id, cards: visible.map { cards[$0] })))
            }
        }
        // Cyclic branch references have no base. Keep those PRs separate.
        for index in cards.indices where !visited.contains(index) && include(cards[index]) {
            ranked.append((index, PullStack(id: cards[index].id, cards: [cards[index]])))
        }
        return ranked.sorted { $0.rank < $1.rank }.map(\.stack)
    }
}

private extension ActivityCard {
    var headBranch: String? {
        guard let pull else { return rows.first?.latest.headBranch }
        return pull.isCrossRepository == true ? nil : pull.headRefName
    }

    var baseBranch: String? {
        guard let pull else { return rows.first?.latest.baseBranch }
        let defaultBranch = pull.baseRepository?.defaultBranchRef?.name
        return pull.baseRefName == defaultBranch ? nil : pull.baseRefName
    }

    func canFollow(_ parent: ActivityCard) -> Bool {
        // Merged branches may have been deleted and recreated for different work.
        guard parent.pull?.merged == true || pull?.merged == true else { return true }
        guard let base = pull?.baseRefOid else { return false }
        return base == parent.pull?.headRefOid
    }
}
