import Foundation

struct PCPQuote {
    let monthlyPayment: Double
    let totalCost: Double
    let amountFinanced: Double
    let balloonPayment: Double
}

enum PCPCalculator {
    /// Standard PCP amortization: the balloon is treated as a single payment due
    /// at the end of the term, discounted back at the monthly rate, same as a
    /// lease residual calculation.
    static func quote(price: Double, deposit: Double, apr: Double, termMonths: Int, balloonPayment: Double) -> PCPQuote {
        let financed = max(price - deposit, 0)
        let monthlyRate = apr / 100 / 12

        let monthlyPayment: Double
        if monthlyRate == 0 {
            monthlyPayment = (financed - balloonPayment) / Double(termMonths)
        } else {
            let discountedBalloon = balloonPayment / pow(1 + monthlyRate, Double(termMonths))
            let numerator = (financed - discountedBalloon) * monthlyRate
            let denominator = 1 - pow(1 + monthlyRate, -Double(termMonths))
            monthlyPayment = numerator / denominator
        }

        let totalCost = deposit + (monthlyPayment * Double(termMonths)) + balloonPayment
        return PCPQuote(
            monthlyPayment: max(monthlyPayment, 0),
            totalCost: totalCost,
            amountFinanced: financed,
            balloonPayment: balloonPayment
        )
    }

    /// Rough guaranteed-minimum-future-value estimate: longer terms and higher
    /// mileage both erode residual value faster.
    static func estimatedBalloonPayment(price: Double, termMonths: Int, annualMileage: Int) -> Double {
        let baseRetention: Double
        switch termMonths {
        case ..<25: baseRetention = 0.55
        case 25..<37: baseRetention = 0.48
        case 37..<49: baseRetention = 0.40
        default: baseRetention = 0.33
        }
        let mileagePenalty = max(0, Double(annualMileage - 10000) / 10000) * 0.03
        let retention = max(baseRetention - mileagePenalty, 0.2)
        return (price * retention).rounded()
    }
}
