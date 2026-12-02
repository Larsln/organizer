# API

All routes start with `/api/v1`. Requests and answers are JSON. Single things
and lists are wrapped in `data`; the few answers that combine several lists
say so below. Errors use HTTP status codes: `401` not signed in, `403` not
allowed, `404` unknown or not yours, `422` invalid input with
`{"message": …, "errors": {field: [messages]}}`. Messages follow the
`Accept-Language` header (`de` or `en`).

Ids of households and things are UUIDs. Every cabinet, box and item also has a
`number`, unique in its household; a label carries `ORG:<C|B|I>:<number>`.

## Signing in

| Route | |
| --- | --- |
| `GET server` | `{name, supported_locales, auth_methods, oidc, registration}`. No token needed. |
| `POST auth/login` | `email`, `password`, `device_name` → `{token, user}` |
| `POST auth/oidc` | `id_token`, `device_name` → `{token, user}`; `404` without a provider |
| `POST auth/register` | `email`, `password` (8+), `device_name`, optional `name` → `{token, user}` |
| `POST auth/forgot-password` | `email` → mails a link to a page that sets a new password |
| `GET auth/user` | The signed-in person |
| `POST auth/logout` | Revokes the token of this device |

Send the token as `Authorization: Bearer <token>` with every other request.

`auth_methods` lists `password` and, if a provider is configured, `oidc`;
`oidc` is `null` or `{issuer, client_id}`. Clients run the authorization code
flow with PKCE against the issuer themselves (the app uses the redirect URI
`putaway://oidc`) and exchange the resulting ID token at `auth/oidc`. A first
sign-in creates the account for the email address in the token. If a local
account uses that address, the sign-in is refused with `422` on `id_token`
unless an administrator released the account with
`php artisan user:link-oidc`. With `PASSWORD_LOGIN=false` the server answers
`auth/login`, `auth/register` and `auth/forgot-password` with `404` and
`registration` is `false`.

## Households

| Route | |
| --- | --- |
| `GET households` | The households of the person, each with their `role` (`owner`, `admin`, `member`) |
| `POST households` | `name`. The creator owns it; it starts with common categories. |
| `PATCH households/{id}` | `name`, `hide_empty_items` (what new items do once they are used up). Owner and admins. |
| `DELETE households/{id}` | With everything in it. Owner only. |
| `POST households/{id}/leave` | The oldest member takes over from a leaving owner; an empty household is deleted. |
| `GET households/{id}/members` | `user_id`, `role`, `name`, `email` |
| `DELETE households/{id}/members/{user}` | Owner and admins; the owner cannot be removed. |
| `GET households/{id}/invitations` | Open invitations |
| `POST households/{id}/invitations` | `email`. Owner and admins. |
| `DELETE invitations/{id}` | Take an invitation back |
| `GET invitations` | Open invitations addressed to the person |
| `POST invitations/{id}/accept`, `…/decline` | |
| `GET`/`POST households/{id}/categories`, `DELETE categories/{id}` | Names for cabinets, boxes and items |
| `GET`/`POST households/{id}/tags`, `DELETE tags/{id}` | Names for items |

## Places and items

A place is `cabinet_id` or `box_id`; neither means "no fixed place".

| Route | |
| --- | --- |
| `GET households/{id}/cabinets` | Optional `number` |
| `POST households/{id}/cabinets` | `title`, `description`, `location`, `categories` (names) |
| `GET`/`PATCH`/`DELETE cabinets/{id}` | `DELETE …?with_contents=1` deletes what is in it; otherwise the contents stay without a place. |
| `GET cabinets/{id}/boxes`, `GET cabinets/{id}/items` | What stands or lies directly in it |
| `GET households/{id}/boxes` | Optional `number`, `cabinet_id`, `parent_box_id` |
| `POST households/{id}/boxes` | `title`, `description`, `categories`, a place |
| `GET`/`PATCH`/`DELETE boxes/{id}` | As for cabinets |
| `GET boxes/{id}/boxes`, `GET boxes/{id}/items` | |
| `POST boxes/{id}/move` | A place. A box cannot move into itself or its contents. |
| `POST boxes/{id}/take-out` | Optional `note`. The whole box is out. |
| `POST boxes/{id}/put-back` | Optionally a place other than where it was |
| `GET households/{id}/items` | Optional `number`, `barcode`, a place (`cabinet_id`, `box_id`, `loose=1`), or `used_up=1` |
| `POST households/{id}/items` | `title`, `quantity`, `description`, `external_barcode`, `categories`, `hide_when_empty`, a place |
| `GET`/`PATCH`/`DELETE items/{id}` | `PATCH` also takes `tags` and `hide_when_empty` |

An item whose last piece is gone stays in the lists as empty, or leaves them
when its `hide_when_empty` is set. New items start with the household's
`hide_empty_items`. Items that left the lists are missing from the lists by
place, from the search and from the expiry list; `used_up=1` lists them, their
label still opens them, and adding stock brings them back.
| `GET households/{id}/search?q=…&number=…` | `{hits: [{kind, by_code, cabinet|box|item}], direct}`. `number` is the query read as a label code. |

An item answers with `quantity` (its whole stock), `cabinet_id`/`box_id` (its
first place) and, in a list by place, `place_quantity`.

## Stock

| Route | |
| --- | --- |
| `GET items/{id}/locations` | The places of an item with the pieces at each |
| `POST items/{id}/stock` | `delta`: add pieces, or correct down with a negative number |
| `POST items/{id}/move` | `quantity`, `from` (a place), `to` (a place) |
| `POST items/{id}/take-out` | `quantity`, the place (`location_id` or a place), optional `note`. Without `reason` the pieces are expected back and the stock stays. With `reason` (`consumed`, `gifted`, `sold`, `disposed`, `lost`) they are gone and the stock goes down; `hide_when_empty` sets along the way whether the item leaves the lists once nothing is left. |
| `POST items/{id}/put-back` | `quantity`, optional `removal_ids`, `to` (another place). With `reason` the pieces did not come back and are booked as gone. |
| `GET items/{id}/removals` | Pieces that are out and expected back |
| `GET items/{id}/history` | `[{kind: taken_out|returned|gone, at, quantity, reason, note}]`, newest first |
| `GET households/{id}/out` | `{removals: […], boxes: […]}`: everything that is out |

## Properties and photos

| Route | |
| --- | --- |
| `GET households/{id}/fields` | The properties a household defined |
| `POST households/{id}/fields` | `name`, `kind` (`text`, `number`, `date`, `boolean`), `unit`, `role` (`expiry`). An existing name returns that property. |
| `POST fields/{id}/categories` | `categories` (names): ask for the property on items of these categories |
| `GET items/{id}/fields` | `{values: […], wanted: […]}`: the item's values and what its categories ask for |
| `PUT items/{id}/fields/{field}` | `value` |
| `DELETE items/{id}/fields/{field}` | |
| `PUT items/{id}/best-before` | `date` (`YYYY-MM-DD`), `field_name`, optional `field_id`: defines the expiry property on first use, under that name and id |
| `GET households/{id}/expiring?days=30` | Items whose date is past or near, soonest first |
| `GET items/{id}/photos` | Each with a `url` that works without a token for a few hours |
| `POST items/{id}/photos` | Multipart, field `photo` (JPEG, PNG, HEIC or WebP, up to 15 MB) |
| `PUT items/{id}/photos/order` | `ids`: the photos in the wanted order; photos it does not name follow as they were. The first photo is the one to show for the item |
| `DELETE photos/{id}` | |

## Working offline

A client can keep a copy of a household, change it without a connection and
send the changes later. Three things make that safe.

| Route | |
| --- | --- |
| `GET households/{id}/snapshot` | The whole household in one answer: `household`, `cabinets`, `boxes`, `items`, `locations`, `removals`, `box_removals`, `categories`, `tags`, `fields`, `values` (`item_id`, `field_id` and the value), `category_fields` (`category`, `field_id`), `photos`. The history of items is not part of it. |
| `POST households/{id}/numbers` | `count` (1 to 200) → `{first, last}`: label numbers set aside for the person who asks. Nobody else gets them. |

**Ids and numbers chosen by the client.** Every route that creates something
takes an optional `id` (a UUID): cabinets, boxes, items, categories, tags,
properties, photos, and `take-out` for the removal it records. Later changes
can then name the thing before the server has answered. Cabinets, boxes and
items also take a `number`; it has to be one the person reserved and that no
thing uses yet, otherwise the answer is `422`. Without `id` and `number` the
server chooses, as before.

**Changes that arrive twice.** A change (anything but `GET`) may carry an
`Idempotency-Key` header of up to 64 characters. The server carries a change
out once per person and key: a key that already went through is answered with
`204` and the header `Idempotent-Replay: true`, and changes nothing. A change
that was refused did not use up its key. A client that lost the connection in
the middle of a request simply sends it again.
