import { IsString, IsUUID, Length, Matches, MaxLength } from 'class-validator';

export class DraftDto {
  @IsString() @Length(10, 5000) terms!: string;
}
export class SignDto {
  @IsUUID() versionId!: string;
  @Matches(/^\d{6}$/) code!: string;
  // Base64 PNG only (the prefix is the PNG file header).
  @MaxLength(500_000) @Matches(/^iVBORw0KGgo[A-Za-z0-9+/]+={0,2}$/) imagePng!: string;
}
