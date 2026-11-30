//
//  PageTitle.swift
//  Red Pen
//
//  Created by Daniel Aguila on 10/31/26.
//

import SwiftUI

struct PageTitle: View {
    let marked: String
    var rest: String = ""
    let subtitle: LocalizedStringKey

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 0) {
                Text(marked)
                    .foregroundStyle(Color.accentColor)
                Text(rest)
            }
            .font(.largeTitle.weight(.heavy))

            Text(subtitle)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }
}

#Preview {
    PageTitle(marked: "오답", rest: "노트", subtitle: "Your wrong-answer notebook")
        .padding()
}
