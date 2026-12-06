import Foundation

private func taxFor(_ legal: Legal, _ profit: Double, _ e: Double) -> Double {
    guard profit > 0 else { return 0 }
    var tax = 0.0, prev = 0.0
    for (limit, rate) in legal.brackets {
        let up = limit * e
        let part = min(profit, up) - prev
        if part > 0 { tax += part * rate }
        prev = up
        if profit <= up { break }
    }
    return tax
}

extension GameState {
    /// Eén spelmaand vooruit.
    mutating func tick() {
        guard over == nil, pending == nil else { return }
        t += 1
        let y = year, e = scaleE(y)
        mods.removeAll { $0.until < t }
        memPhase += 2 * Double.pi / 52
        updateRivals(y)
        let T = tech
        progressResearch()
        progressDevelopment(y, e)
        progressFab()
        runMarket(y, e, T)
        runDivisions(y, e)
        runSoftware(e)
        processContracts()
        maybeOfferContract()
        runFixedCosts(y, e)
        closeBooks(y, e)
        updateBrandAndStock(y, e)
        runEvents(y, e)
        hist.append(Hist(t: t, rev: mRev, profit: mProfit, cash: totalCash, worth: netWorth, stock: stock.price))
        if year >= endYear && !finished {
            finished = true
            addLog("Het is 2040! Je spel is voltooid: je kunt doorspelen of je score bekijken.", kind: 1)
        }
    }

    // MARK: Concurrenten

    mutating func updateRivals(_ y: Double) {
        for i in rivals.indices {
            for k in Array(rivals[i].w.keys) {
                var b = rivals[i].base[k] ?? 0
                if let end = rivals[i].end, y > end { b -= 0.002 }
                if let best = products.filter({ $0.status == .sale && $0.seg == k }).map({ $0.score }).max(),
                   best > (rivals[i].str[k] ?? 0) + 0.3 { b += difficulty.rivalCatchUp }
                b = clamp(b, -0.6, 0.8)
                rivals[i].base[k] = b
                let s = rivals[i].str[k] ?? 0
                rivals[i].str[k] = s + 0.04 * (b - s) + 0.02 * gauss()
            }
        }
    }

    // MARK: Onderzoek, ontwikkeling, fab

    mutating func progressResearch() {
        var finishedIds: [String] = []
        for i in researchActive.indices {
            researchActive[i].left -= 1
            if researchActive[i].left <= 0 { finishedIds.append(researchActive[i].id) }
        }
        for id in finishedIds {
            researchDone.insert(id)
            researchActive.removeAll { $0.id == id }
            if let it = researchById[id] { raiseField(fieldForCategory(it.cat), by: 2); raiseField("rnd", by: 1) }
            addLog("Onderzoek voltooid: \(researchById[id]?.name ?? id).", kind: 1)
        }
    }

    mutating func progressDevelopment(_ y: Double, _ e: Double) {
        for i in products.indices where products[i].status == .dev {
            products[i].devLeft -= 1
            if products[i].devLeft <= 0 {
                products[i].status = .sale
                products[i].launchT = t
                if products[i].contractId != nil {
                    evaluateSample(productIndex: i)
                    if products[i].status != .sale { continue }
                }
                addLog("Product gelanceerd: \(products[i].name) (\(segmentById[products[i].seg]?.name ?? "")).", kind: 1)
                if products[i].bug {
                    chargeRoot(e * 0.8)
                    brand = max(0, brand - 0.08)
                    addLog("Erratum in \(products[i].name)! Terugroepactie kost \(money(e * 0.8)) en schaadt je merk.", kind: 3)
                }
            }
        }
    }

    mutating func progressFab() {
        for i in fab.queue.indices { fab.queue[i].left -= 1 }
        for job in fab.queue where job.left <= 0 {
            if job.isTech {
                fab.tech = job.tech
                addLog("Fab omgebouwd naar \(nodeTable[job.tech].name).", kind: 1)
            } else {
                fab.k += job.amount
                addLog("Fab-uitbreiding klaar: +\(nl(job.amount, 1))k wafers per maand.", kind: 1)
            }
        }
        fab.queue.removeAll { $0.left <= 0 }
    }

    // MARK: Markt, productie en verkoop

    private struct Plan {
        var i: Int
        var dpw = 1.0, yO = 0.1, yF = 0.1
        var own = false, fnd = false
        var margin = 0.0
    }

    mutating func runMarket(_ y: Double, _ e: Double, _ T: Tech) {
        segShare = [:]; segDemand = [:]; segRivalA = [:]
        for i in products.indices { products[i].units = 0; products[i].revenue = 0; products[i].profit = 0; products[i].demand = 0; products[i].share = 0 }
        let pkgLvl = level("packaging")
        let dI = entIndex(labEnt) ?? 0, fI = entIndex(fab.ent) ?? 0, aI = entIndex(divEnt["assembly"] ?? 0) ?? 0
        let fm = foundryPriceMod
        var plans: [Plan] = []
        var ownShareSum = 0.0, ownShareN = 0.0
        var contractDemand: [Int: Double] = [:]

        for s in segments where y >= s.start {
            let D = segVol(s, y) * segMod(s.id)
            let rA = rivalAttraction(s)
            let idxs = products.indices.filter { products[$0].status == .sale && products[$0].seg == s.id }
            var Aof: [Int: Double] = [:]
            var sumA = 0.0
            for i in idxs {
                var plan = Plan(i: i)
                let p = products[i]
                plan.dpw = dieCount(p.area, p.node)
                let mF = foundryMaturity(p.node, y)
                plan.yF = yieldFor(p.area, p.node, maturity: mF, T)
                let mO = max(mF * 0.5, clamp(Double(fab.nodeExp[String(p.node)] ?? 0) / 30 * T.yieldM * maturityBonus, 0, 1))
                plan.yO = yieldFor(p.area, p.node, maturity: mO, T)
                plan.own = fab.tech >= p.node && fab.k > 0
                plan.fnd = foundryAvailable(p.node, y)
                let wafer = nodeTable[p.node].wafer
                products[i].mode = plan.own ? "Eigen fab" : (plan.fnd ? "Foundry" : "Niet te produceren")
                // score en eventueel automatische prijs
                var sc = marketScore(s, perf: p.perf, power: p.power, rel: p.rel, price: p.price, y: y, brand: brand, bonus: divisionBonus(s.id))
                if p.autoPrice && (p.launchT == t || t % 3 == 0 || p.score == 0) && (plan.own || plan.fnd) {
                    products[i].score = sc
                    let cost = unitCostEstimate(products[i])
                    let np = optimalPrice(seg: s, perf: p.perf, power: p.power, rel: p.rel, unitCost: cost, excluding: p.id)
                    products[i].price = np
                    sc = marketScore(s, perf: p.perf, power: p.power, rel: p.rel, price: np, y: y, brand: brand, bonus: divisionBonus(s.id))
                }
                products[i].score = sc
                let ramp = min(1, Double(t - p.launchT + 1) / 8)
                var a = (plan.own || plan.fnd) ? exp(beta * sc) * ramp : 0
                if let cid = p.contractId, let c = contracts.first(where: { $0.id == cid && $0.status == .active }) {
                    a = 0
                    contractDemand[i] = (plan.own || plan.fnd) ? c.qty : 0
                }
                Aof[i] = a
                sumA += a
                let varCost = plan.own ? 0.28 * wafer * ownWaferFactor : wafer * fm
                plan.margin = (products[i].price - 0) * plan.dpw * (plan.own ? plan.yO : plan.yF) - varCost
                plans.append(plan)
            }
            let total = outsideA + rA + sumA
            segDemand[s.id] = D
            segRivalA[s.id] = rA
            if !idxs.isEmpty {
                segShare[s.id] = sumA / total
                ownShareSum += sumA / total; ownShareN += 1
            }
            for i in idxs {
                products[i].demand = D * (Aof[i] ?? 0) / total
                products[i].share = (Aof[i] ?? 0) / total
                if let q = contractDemand[i] { products[i].demand = q; products[i].share = D > 0 ? q / D : 0 }
            }
        }
        avgShareCache = ownShareN > 0 ? ownShareSum / ownShareN : 0

        // Productieplanning: eigen fab eerst, de rest naar de foundry
        var capLeft = fab.k * 1000 * capMod
        var usedWafers = 0.0
        plans.sort { $0.margin > $1.margin }
        for plan in plans {
            var p = products[plan.i]
            let s = segmentById[p.seg]!
            let wafer = nodeTable[p.node].wafer
            var units = 0.0, ownW = 0.0, fndW = 0.0
            if plan.own && capLeft > 0 && p.demand > 0 {
                let need = p.demand / (plan.dpw * plan.yO)
                let use = min(need, capLeft)
                capLeft -= use; ownW = use; usedWafers += use
                units += use * plan.dpw * plan.yO
            }
            let remain = p.demand - units
            if remain > 0.5 && plan.fnd {
                fndW = remain / (plan.dpw * plan.yF)
                units += remain
            }
            if ownW > 0 { fab.nodeExp[String(p.node), default: 0] += 1 }
            p.mode = ownW > 0 && fndW > 0 ? "Eigen fab + foundry" : ownW > 0 ? "Eigen fab" : fndW > 0 ? "Foundry" : (plan.own || plan.fnd ? "Geen capaciteit" : "Niet te produceren")

            let ownVar = ownW * 0.28 * wafer * ownWaferFactor
            let fndCost = fndW * wafer * fm
            let pkg = units * packagingCost(s, p.area, y, pkgLevel: pkgLvl, T) * pkgFactor
            let revenue = units * p.price
            let cost = fndCost + pkg + ownVar * (fI == dI ? 1 : 1.25)
            entities[dI].flow.rev += revenue
            entities[dI].flow.cost += cost
            if fI != dI {
                entities[fI].flow.cost += ownVar
                entities[fI].flow.rev += ownVar * 1.25
                entities[fI].flow.interco += ownVar * 1.25
            }

            // Eigen apparaten (assemblage)
            var devProfit = 0.0
            let f = min(1, 0.2 * Double(level("assembly")))
            if f > 0 && units > 0 {
                let uc = units * f
                let devRev = uc * p.price * s.dm
                var m = 0.03 + 0.015 * Double(level("memory")) + 0.04 * brand
                if ["pc", "laptop", "phone", "console", "home"].contains(s.id) { m += 0.025 * Double(level("display")) }
                if ["phone", "laptop", "iot", "auto"].contains(s.id) { m += 0.015 * Double(level("battery")) }
                m += deviceMarginBonus
                m = clamp(m, 0.04, 0.3)
                entities[aI].flow.rev += devRev
                entities[aI].flow.cost += devRev * (1 - m)
                entities[dI].flow.interco += uc * p.price
                devProfit = devRev * m
            }
            p.units = units
            p.revenue = revenue
            p.profit = revenue - cost + devProfit
            p.totalUnits += units
            p.totalRevenue += revenue
            products[plan.i] = p
        }
        fab.used = usedWafers
        let cap = fab.k * 1000
        utilization = cap > 0 ? usedWafers / cap : 0
    }

    // MARK: Secties

    mutating func runDivisions(_ y: Double, _ e: Double) {
        let ef = econFactor
        for d in divSpecs {
            let lvl = Double(level(d.id))
            guard lvl > 0, y >= d.year - 1 else { continue }
            let idx = entIndex(divEnt[d.id] ?? 0) ?? 0
            var rev = 0.0, cost = 0.0
            switch d.id {
            case "memory":
                let cyc = memIndex
                rev = e * 0.9 * lvl * cyc * ef * (1 + 0.12 * Double(toolCount("memline"))) * (2 - fieldMult("memory"))
                let m = clamp(0.14 + 0.55 * (cyc - 1), -0.4, 0.4)
                cost = rev * (1 - m) + e * 0.05 * lvl
            case "packaging":
                rev = e * 0.3 * lvl * ef; cost = rev * 0.78 + e * 0.02 * lvl
            case "assembly":
                cost = e * 0.08 * lvl
            case "software":
                cost = e * 0.04 * lvl          // projecten draaien in runSoftware
            case "ip":
                let lead = Double(tech.arch) - Double(industryTech(y).arch) + 2
                rev = e * 0.12 * lvl * clamp(lead / 2, 0.2, 2) * ef; cost = rev * 0.3 + e * 0.02 * lvl
            case "materials":
                rev = e * 0.25 * lvl * ef; cost = rev * 0.85 + e * 0.02 * lvl
            case "equipment":
                rev = e * 0.35 * lvl * ef; cost = rev * 0.84 + e * 0.03 * lvl
            case "foundry":
                let idle = max(0, fab.k * 1000 * capMod - fab.used)
                let sold = idle * min(1, lvl / 3) * 0.7 * ef
                let wafer = nodeTable[fab.tech].wafer
                rev = sold * wafer * 0.9
                cost = sold * wafer * 0.28 + e * 0.05 * lvl
            case "display":
                rev = e * 0.7 * lvl * ef * (1 + 0.12 * Double(toolCount("glass"))) * (2 - fieldMult("display")); cost = rev * 0.89 + e * 0.04 * lvl
            case "battery":
                rev = e * 0.45 * lvl * ef; cost = rev * 0.87 + e * 0.03 * lvl
            case "cloud":
                rev = e * 0.9 * lvl * (0.1 + logi((y - 2012) / 3.5)) * ef * (1 + toolEffect("rack", per: 0.003, cap: 1))
                cost = rev * 0.72 + e * 0.15 * lvl
            default: break
            }
            entities[idx].flow.rev += rev
            entities[idx].flow.cost += cost
        }
    }

    mutating func runFixedCosts(_ y: Double, _ e: Double) {
        let lab = entIndex(labEnt) ?? 0
        entities[lab].flow.cost += e * 0.03 * pow(Double(labLevel), 1.3)
        entities[lab].flow.cost += e * 0.02 * pow(Double(marketing), 1.2) * (marketing > 0 ? 1 : 0)
        let fi = entIndex(fab.ent) ?? 0
        entities[fi].flow.cost += fab.k * nodeTable[fab.tech].capex * 1e6 * 0.012
        let subs = Double(entities.count - 1)
        for i in entities.indices {
            entities[i].flow.cost += e * entities[i].legal.overhead
            if i == 0 { entities[i].flow.cost += e * 0.01 * subs }
        }
    }

    // MARK: Boekhouding

    mutating func closeBooks(_ y: Double, _ e: Double) {
        let rate = interestRate(y) + modSum("rate")
        var totalRev = 0.0, totalNet = 0.0
        for i in entities.indices {
            var en = entities[i]
            let f = en.flow
            let cost = f.cost + 0.04 * f.rev
            let overdraft = en.cash < 0 ? -en.cash * 0.03 : 0
            let interest = en.debt * rate / 12 + overdraft
            let dep = en.capexBook / 72
            en.capexBook = en.capexBook - dep + f.capex
            let pre = f.rev - cost - interest - dep
            var tax = 0.0
            if pre > 0 {
                let use = min(en.loss, pre)
                en.loss -= use
                tax = taxFor(en.legal, pre - use, e)
            } else {
                en.loss += -pre
            }
            let net = pre - tax
            en.cash += f.rev - cost - interest - tax - f.capex
            let extRev = max(0, f.rev - f.interco)
            en.hist.append(HistPoint(rev: extRev, pre: pre, net: net))
            if en.hist.count > 24 { en.hist.removeFirst() }
            totalRev += extRev
            totalNet += net
            en.flow = MonthFlow()
            entities[i] = en
        }
        mRev = totalRev
        mProfit = totalNet
        stock.acc += totalNet

        // Dividend, garanties en faillissementen
        var bankrupt: [Int] = []
        for i in entities.indices {
            let net = entities[i].hist.last?.net ?? 0
            let monthCost = max(0, (entities[i].hist.last?.rev ?? 0) - (entities[i].hist.last?.pre ?? 0))
            if let pIdx = entities[i].parent.flatMap({ pid in entities.firstIndex { $0.id == pid } }) {
                if entities[i].guarantee && entities[i].cash < 0 && entities[pIdx].cash > 0 {
                    let help = min(-entities[i].cash, entities[pIdx].cash * 0.5)
                    entities[pIdx].cash -= help; entities[i].cash += help
                }
                if net > 0 && entities[i].payout > 0 {
                    let buffer = monthCost * 3
                    let pay = min(net * entities[i].payout, max(0, entities[i].cash - buffer))
                    entities[i].cash -= pay
                    entities[pIdx].cash += pay * entities[i].pct
                }
            } else if i == 0 && net > 0 && entities[0].payout > 0 {
                let pay = min(net * entities[0].payout, max(0, entities[0].cash))
                entities[0].cash -= pay
                personal += pay * founderPct * (entities[0].legal == .eenmanszaak ? 1 : 0.85)
            }
            let limit = e * 0.3 + monthCost * 1.5
            if entities[i].cash < -limit { entities[i].negMonths += 1 } else { entities[i].negMonths = 0 }
            if entities[i].negMonths >= 3 { bankrupt.append(entities[i].id) }
        }
        for id in bankrupt { declareBankrupt(id) }
    }

    mutating func declareBankrupt(_ id: Int) {
        guard let idx = entIndex(id) else { return }
        if idx == 0 {
            over = entities[0].legal.personalLiability
                ? "Persoonlijk failliet: als eenmanszaak was je privé aansprakelijk voor alle schulden."
                : "Faillissement: \(companyName) kan zijn schulden niet meer betalen."
            return
        }
        let name = entities[idx].name
        for d in divSpecs where divEnt[d.id] == id { divLevel[d.id] = 0; divEnt[d.id] = 0 }
        if labEnt == id {
            products.removeAll(); labEnt = 0
            addLog("Het ontwerpbedrijf \(name) ging failliet: al je producten zijn verloren.", kind: 3)
        }
        if fab.ent == id { fab = Fab(); fab.k = 0; fab.ent = 0 }
        entities.remove(at: idx)
        addLog("Dochter \(name) is failliet verklaard. De moeder verliest haar belang, maar is niet aansprakelijk.", kind: 3)
    }

    // MARK: Merk, beurs

    mutating func updateBrandAndStock(_ y: Double, _ e: Double) {
        let L = Double(marketing)
        brand += 0.005 * L * (1 - brand) - 0.004 * brand + 0.01 * avgShareCache * (1 - brand)
        brand = clamp(brand, 0, 1)
        if root.legal == .ipo {
            let target = consolidatedEquity * stock.sentiment / stock.shares
            stock.price += 0.3 * (target - stock.price)
            if t % 3 == 0 {
                let surprise = stock.expect > 0 ? clamp((stock.acc - stock.expect) / stock.expect, -1, 1) : 0
                stock.sentiment = clamp(stock.sentiment + 0.12 * surprise - 0.02 * (stock.sentiment - 1), 0.4, 1.8)
                stock.expect = max(stock.acc, 0) * 1.03
                stock.acc = 0
            }
        }
        if founderPct < 0.2, entities[0].hist.count >= 12, entities[0].net12 < 0 {
            over = "Ontslagen als CEO: de investeerders bezitten de meerderheid en verloren het vertrouwen."
        }
    }

    // MARK: Gebeurtenissen

    mutating func runEvents(_ y: Double, _ e: Double) {
        for ev in historicalEvents where !fired.contains(ev.id) && y >= ev.time {
            fired.insert(ev.id)
            ev.apply(&self)
            addLog(ev.text, kind: 2)
        }
        guard rand() < difficulty.eventRate else { return }
        let r = randomEvents.filter { $0.minYear <= y }
        let c = choiceEvents.filter { $0.minYear <= y }
        let total = r.reduce(0) { $0 + $1.weight } + c.reduce(0) { $0 + $1.weight }
        var pick = rand() * total
        for ev in r {
            pick -= ev.weight
            if pick <= 0 { ev.apply(&self); addLog(ev.text, kind: 2); return }
        }
        for ev in c {
            pick -= ev.weight
            if pick <= 0 {
                pending = Pending(id: ev.id, title: ev.title, text: ev.text(self), options: ev.options.map { $0.0 })
                return
            }
        }
    }
}
