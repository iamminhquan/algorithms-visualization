import { describe, expect, test } from "bun:test";
import {
  ADMIN_PATH,
  AFTER_SIGN_IN_PATH,
  getHomePathForRole,
  getPostLoginPath,
  getSafeCallbackUrl,
} from "@/features/auth/routes";

describe("đường dẫn sau đăng nhập", () => {
  test("ưu tiên callbackUrl hợp lệ", () => {
    expect(getPostLoginPath("/learning/classes", "student")).toBe(
      "/learning/classes",
    );
    expect(getPostLoginPath("/admin/users", "admin")).toBe("/admin/users");
  });

  test("admin và teacher về trang quản trị khi không có callbackUrl", () => {
    expect(getHomePathForRole("admin")).toBe(ADMIN_PATH);
    expect(getHomePathForRole("teacher")).toBe(ADMIN_PATH);
  });

  test("student và vai trò không xác định về trang chủ", () => {
    expect(getHomePathForRole("student")).toBe(AFTER_SIGN_IN_PATH);
    expect(getHomePathForRole(undefined)).toBe(AFTER_SIGN_IN_PATH);
  });

  test("bỏ callbackUrl không an toàn để dùng trang mặc định của vai trò", () => {
    expect(getPostLoginPath("//evil.example.com", "admin")).toBe(ADMIN_PATH);
    expect(getPostLoginPath("/\\evil.example.com", "student")).toBe(
      AFTER_SIGN_IN_PATH,
    );
    expect(getPostLoginPath("https://evil.example.com", "student")).toBe(
      AFTER_SIGN_IN_PATH,
    );
    expect(getSafeCallbackUrl("//evil.example.com")).toBe(AFTER_SIGN_IN_PATH);
  });
});
