import { ValidateBy, type ValidationOptions } from 'class-validator';

const MAX_LENGTH = 32;
const PICTURE =
  /^(?:\p{Extended_Pictographic}|\p{Regional_Indicator}{2}|[0-9#*]\uFE0F?\u20E3)/u;
const characters = new Intl.Segmenter('en', { granularity: 'grapheme' });

/** One emoji and nothing else, of any age and with any skin tone. */
export const isEmoji = (value: unknown): boolean =>
  typeof value === 'string' &&
  value.length <= MAX_LENGTH &&
  PICTURE.test(value) &&
  [...characters.segment(value)].length === 1;

export const IsEmoji = (options?: ValidationOptions): PropertyDecorator =>
  ValidateBy(
    {
      name: 'isEmoji',
      validator: {
        validate: isEmoji,
        defaultMessage: () => '$property must be a single emoji',
      },
    },
    options,
  );
