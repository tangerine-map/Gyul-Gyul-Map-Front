import type { Metadata } from "next";
import "./globals.css";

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
    <html lang="en" className="h-full antialiased">
      <body className="min-h-full flex flex-col">{children}</body>
    </html>
  );
}
