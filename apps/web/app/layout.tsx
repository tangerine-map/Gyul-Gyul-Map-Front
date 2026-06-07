import type { Metadata } from "next";
import "@src/shared/styles/globals.css";

export const metadata: Metadata = {
  title: "귤귤맵",
  description: "제주도 여행을 위한 여행 길라잡이 귤귤맵",
};

export default function RootLayout({
  children,
}: Readonly<{
  children: React.ReactNode;
}>) {
  return (
    <html lang="ko" className="h-full antialiased">
      <body>
        <div className="app-shell flex flex-col">{children}</div>
      </body>
    </html>
  );
}
